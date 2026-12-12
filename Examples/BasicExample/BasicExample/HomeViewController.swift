import UIKit
import ALLaunchGuard

/// 首页：展示"本次启动已执行的启动任务"清单与调试入口。
///
/// 注意：本 VC 仅在正常启动路径下被构建——
/// 安全模式启动时 SceneDelegate 以 isSafeModeWindowActive 门控短路（不构建
/// window/rootVC），本页不会出现。
///
/// DEBUG 限定入口（spec: example-apps MODIFIED）：
/// - 顶部"模拟连续启动闪退"开关：开启后接下来几次启动在存活窗口内
///   自动崩溃，达到闪退阈值后下次启动进入安全模式并自动结束演示
///   （默认阈值 3：前两次启动自动崩溃、第三次启动接管；一键闭环）；
/// - 底部"模拟启动闪退"按钮：单次手动崩溃（旧入口，保留）；
/// - 右上角"直接进入安全模式"：跳过闪退链路直连（旧入口，保留）。
final class HomeViewController: UITableViewController {

    // MARK: - 模拟的启动任务清单

    private let launchTasks: [(icon: String, title: String, detail: String)] = [
        ("network", "初始化网络", "URLSession 配置 / DNS 预热"),
        ("externaldrive.badge.timemachine", "加载数据库", "打开 SQLite / 执行迁移"),
        ("paintbrush", "准备主题资源", "解析主题色与图标"),
        ("house", "渲染首页", "构建根视图层级"),
    ]

    private let cellID = "LaunchTaskCell"

    /// 安全模式最小任务一次性横幅的 UserDefaults key（与 AppDelegate 步骤 2
    /// 注册的演示豁免标记一致）：展示后清零，不常驻
    private static let safeModeTaskRanKey = "BasicExample.safeModeMinimalTaskRan"

    // MARK: - 连续闪退演示开关（DEBUG 限定）

    #if DEBUG
    /// "模拟连续启动闪退"开关：状态绑定剩余自动崩溃次数（remaining > 0）
    private let autoCrashSwitch = UISwitch()
    #endif

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "启动任务"
        view.backgroundColor = .systemBackground
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: cellID)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        #if DEBUG
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "进入安全模式", style: .plain, target: self, action: #selector(enterSafeModeTapped))
        var style: UIButton.Configuration
        if #available(iOS 26.0, *) {
            style = .prominentGlass()
        } else {
            style = .filled()
        }
        style.title = "模拟启动闪退"
        style.titleLineBreakMode = .byWordWrapping
        style.buttonSize = .large
        let crashButton = UIButton(configuration: style)
        crashButton.tintColor = .systemRed
        crashButton.addTarget(self, action: #selector(simulateCrashTapped), for: .touchUpInside)
        tableView.tableFooterView = panel([crashButton])
        #endif

        var header: [UIView] = []
        if UserDefaults.standard.bool(forKey: Self.safeModeTaskRanKey) {
            header.append(label("上次安全模式启动：最小任务已执行（示例）", style: .headline))
            UserDefaults.standard.set(false, forKey: Self.safeModeTaskRanKey)
        }
        #if DEBUG
        let title = label("模拟连续启动闪退", style: .headline)
        autoCrashSwitch.accessibilityLabel = title.text
        autoCrashSwitch.addTarget(self, action: #selector(toggleCrash), for: .valueChanged)
        let row = UIStackView(arrangedSubviews: [title, autoCrashSwitch])
        row.spacing = 12
        row.alignment = .center
        header.append(row)
        let detail = label("开启后重启 App，前两次启动将自动闪退，第三次进入安全模式并关闭演示。", style: .subheadline)
        detail.textColor = .secondaryLabel
        header.append(detail)
        NotificationCenter.default.addObserver(self, selector: #selector(refreshSwitch),
                                               name: UserDefaults.didChangeNotification, object: nil)
        refreshSwitch()
        #endif
        if !header.isEmpty {
            tableView.tableHeaderView = panel(header)
            tableView.tableHeaderView?.backgroundColor = .secondarySystemBackground
        }
    }

    private func label(_ text: String, style: UIFont.TextStyle) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        return label
    }

    #if DEBUG
    @objc private func refreshSwitch() {
        DispatchQueue.main.async { [weak self] in
            self?.autoCrashSwitch.isOn = BasicExampleCrashSimulator.shared.isArmed
        }
    }

    @objc private func toggleCrash() {
        if autoCrashSwitch.isOn {
            BasicExampleCrashSimulator.shared.arm()
        } else {
            BasicExampleCrashSimulator.shared.disarm()
        }
    }
    #endif

    private func panel(_ views: [UIView]) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = 10
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 16, left: 20, bottom: 16, right: 20)
        return stack
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // UITableView 用 frame 缓存页眉页脚，窗口宽度或字号改变时重新测量。
        let width = tableView.bounds.width
        guard width > 0 else { return }
        for panel in [tableView.tableHeaderView, tableView.tableFooterView].compactMap({ $0 }) {
            let height = ceil(panel.systemLayoutSizeFitting(
                CGSize(width: width, height: 0),
                withHorizontalFittingPriority: .required,
                verticalFittingPriority: .fittingSizeLevel
            ).height)
            guard panel.frame.height != height else { continue }
            panel.frame.size = CGSize(width: width, height: height)
            if panel === tableView.tableHeaderView {
                tableView.tableHeaderView = panel
            } else {
                tableView.tableFooterView = panel
            }
        }
    }

    #if DEBUG
    @objc private func enterSafeModeTapped() {
        ALLaunchGuard.shared.enterSafeModeForTesting()
    }

    @objc private func simulateCrashTapped() {
        fatalError("模拟启动闪退")
    }
    #endif

    // MARK: - UITableViewDataSource

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        launchTasks.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: cellID, for: indexPath)
        let task = launchTasks[indexPath.row]
        var config = cell.defaultContentConfiguration()
        config.image = UIImage(systemName: task.icon)
        config.imageProperties.tintColor = .systemGreen
        config.text = task.title
        config.secondaryText = task.detail
        config.textProperties.numberOfLines = 0
        config.secondaryTextProperties.numberOfLines = 0
        cell.contentConfiguration = config
        cell.accessoryType = .checkmark
        return cell
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        "本次启动已执行的启动任务（\(launchTasks.count) 项）"
    }
}
