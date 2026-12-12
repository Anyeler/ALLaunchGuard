#if canImport(UIKit)
import UIKit

/// 三个区域独立滚动，避免大字号或横屏时说明和重启提示挤掉修复列表。
final class RepairView: UIView {
    private let icon: UIImageView
    private let intro: RepairPanel
    private let table: UITableView
    private let footer: RepairPanel

    init(icon: UIImageView, intro: [UIView], table: UITableView, footer: [UIView]) {
        self.icon = icon
        self.intro = RepairPanel(views: [icon] + intro)
        self.table = table
        self.footer = RepairPanel(views: footer)
        super.init(frame: .zero)
        backgroundColor = .systemBackground
        table.contentInsetAdjustmentBehavior = .never
        table.alwaysBounceHorizontal = false
        addSubview(self.intro)
        addSubview(table)
        addSubview(self.footer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let safe = safeAreaLayoutGuide.layoutFrame
        guard safe.width > 0, safe.height > 0 else { return }
        var division: CGRect?
        var occlusions: [CGRect] = []
        if #available(iOS 27.1, *) {
            division = reservedRegions(kind: .division).first { safe.intersects($0.frame) }?.frame
            occlusions = reservedRegions(kind: .occlusion).map { $0.frame }
        }
        let layout = RepairLayout(safe: safe, division: division, occlusions: occlusions)
        var actions = layout.actions
        let compact = (layout.intro?.height ?? actions.height) < 500
        if icon.isHidden != compact { icon.isHidden = compact }
        if let separate = layout.intro {
            intro.frame = separate
        } else {
            let height = min(intro.fittingHeight(width: actions.width), actions.height * 0.39)
            (intro.frame, actions) = actions.divided(atDistance: height, from: .minYEdge)
        }
        let height = min(footer.fittingHeight(width: actions.width), actions.height * 0.48)
        let parts = actions.divided(atDistance: height, from: .maxYEdge)
        footer.frame = parts.slice
        let list = parts.remainder
        if table.frame != list {
            // 保持第一个可见动作的位置，宽度变化可能导致单元格重新换行。
            let first = table.indexPathsForVisibleRows?.first
            let offset = first.map { table.contentOffset.y - table.rectForRow(at: $0).minY } ?? 0
            table.frame = list
            // 分屏收窄时 UIKit 可能沿用旧内容宽度的水平偏移。
            table.contentOffset.x = 0
            if let first = first, !table.isDragging, !table.isDecelerating {
                table.layoutIfNeeded()
                let y = table.rectForRow(at: first).minY + offset
                table.contentOffset.y = max(0, min(y, table.contentSize.height - table.bounds.height))
            }
        }
    }
}

private final class RepairPanel: UIScrollView {
    private let stack: UIStackView

    init(views: [UIView]) {
        stack = UIStackView(arrangedSubviews: views)
        super.init(frame: .zero)
        contentInsetAdjustmentBehavior = .never
        stack.axis = .vertical
        stack.spacing = 12
        stack.isLayoutMarginsRelativeArrangement = true
        stack.insetsLayoutMarginsFromSafeArea = false
        stack.layoutMargins = UIEdgeInsets(top: 16, left: 20, bottom: 16, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: contentLayoutGuide.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentLayoutGuide.trailingAnchor),
            stack.widthAnchor.constraint(equalTo: frameLayoutGuide.widthAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    func fittingHeight(width: CGFloat) -> CGFloat {
        ceil(stack.systemLayoutSizeFitting(
            CGSize(width: width, height: 0),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height)
    }
}
#endif
