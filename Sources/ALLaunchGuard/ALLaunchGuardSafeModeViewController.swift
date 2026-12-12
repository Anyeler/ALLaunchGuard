#if canImport(UIKit)
import UIKit

/// 同一接管会话的窗口共享动作和进度，每个窗口保留独立的滚动位置。
public final class ALLaunchGuardSafeModeViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let session: RepairSession
    private let config: ALLaunchGuardConfig
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let hint = UILabel()
    private let restart = UIButton(type: .system)
    private weak var confirmation: UIAlertController?

    public convenience init(launchGuard: ALLaunchGuard = .shared, config: ALLaunchGuardConfig = .default) {
        self.init(session: RepairSession(launchGuard: launchGuard), config: config)
    }

    init(session: RepairSession, config: ALLaunchGuardConfig) {
        self.session = session
        self.config = config
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    public override func loadView() {
        let symbol = UIImage.SymbolConfiguration(pointSize: 52)
        let icon = UIImageView(image: UIImage(systemName: "exclamationmark.triangle.fill", withConfiguration: symbol))
        icon.contentMode = .scaleAspectFit
        icon.tintColor = config.tintColor
        let title = UILabel()
        let message = UILabel()
        configure(title, text: config.title, style: .title1)
        title.textColor = .label
        title.accessibilityTraits = .header
        configure(message, text: config.message, style: .body)
        configure(hint, text: config.restartHint, style: .subheadline)

        var style: UIButton.Configuration
        if #available(iOS 26.0, *) {
            style = .prominentGlass()
        } else {
            style = .filled()
        }
        style.title = config.restartButtonTitle
        style.titleLineBreakMode = .byWordWrapping
        style.titleAlignment = .center
        style.buttonSize = .large
        restart.configuration = style
        restart.tintColor = config.tintColor
        restart.addTarget(self, action: #selector(restartButtonTapped), for: .touchUpInside)
        restart.isHidden = true

        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 52
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Action")
        view = RepairView(icon: icon, intro: [title, message], table: tableView, footer: [hint, restart])
    }

    private func configure(_ label: UILabel, text: String, style: UIFont.TextStyle) {
        label.text = text
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        label.numberOfLines = 0
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(self, selector: #selector(refresh),
                                               name: RepairSession.changed, object: session)
        refresh()
    }

    @objc private func refresh() {
        tableView.allowsSelection = !session.isRunning
        for cell in tableView.visibleCells {
            if let path = tableView.indexPath(for: cell) { configure(cell, at: path) }
        }
        if session.hasSuccess {
            hint.font = .preferredFont(forTextStyle: .headline)
            hint.textColor = config.tintColor
            restart.isHidden = !config.allowRestartExit
        }
        restart.isEnabled = session.canRestart
        if session.isRunning { confirmation?.dismiss(animated: false) }
        view.setNeedsLayout()
    }

    @objc private func restartButtonTapped() {
        guard session.canRestart, config.allowRestartExit else { return }
        let alert = UIAlertController(title: config.restartButtonTitle,
                                      message: "确认现在重启应用吗？", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "重启", style: .destructive) { [weak self] _ in
            guard self?.session.canRestart == true else { return }
            exit(0)
        })
        confirmation = alert
        present(alert, animated: true)
    }

    public func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        session.actions.count
    }

    public func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Action", for: indexPath)
        configure(cell, at: indexPath)
        return cell
    }

    public func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        session.run(indexPath.row)
    }

    private func configure(_ cell: UITableViewCell, at indexPath: IndexPath) {
        let action = session.actions[indexPath.row]
        let state = session.states[indexPath.row]
        var content = cell.defaultContentConfiguration()
        content.directionalLayoutMargins.leading = 20
        content.image = action.iconSystemName.flatMap { UIImage(systemName: $0) }
            ?? UIImage(systemName: "wrench.and.screwdriver")
        content.text = action.title
        content.textProperties.numberOfLines = 0
        content.textProperties.color = action.isDestructive ? .systemRed : .label
        content.imageProperties.tintColor = action.isDestructive ? .systemRed : config.tintColor
        cell.selectionStyle = .default
        cell.accessoryView = nil
        cell.accessibilityValue = nil
        cell.accessibilityTraits = session.isRunning || state == .success ? [.button, .notEnabled] : .button

        switch state {
        case .idle:
            break
        case .running:
            let spinner = UIActivityIndicatorView(style: .medium)
            spinner.startAnimating()
            cell.accessoryView = spinner
            cell.accessibilityValue = "执行中"
        case .success:
            content.textProperties.color = .secondaryLabel
            content.imageProperties.tintColor = .secondaryLabel
            cell.selectionStyle = .none
            let check = UIImageView(image: UIImage(systemName: "checkmark"))
            check.tintColor = .systemGreen
            cell.accessoryView = check
            cell.accessibilityValue = "已完成"
        case .failed:
            let warn = UIImageView(image: UIImage(systemName: "exclamationmark.circle.fill"))
            warn.tintColor = .systemRed
            cell.accessoryView = warn
            cell.accessibilityValue = "失败，可重试"
        }
        cell.contentConfiguration = content
    }
}
#endif
