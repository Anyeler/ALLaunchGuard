import UIKit
import ALLaunchGuard

/// 主 scene 委托（Info.plist UIApplicationSceneManifest 指定，iOS 26 scene 生命周期适配）。
///
/// 门控范式（与 MPLaunchExample 对齐）：start() 已在 AppDelegate.didFinishLaunching
/// 完成，isSafeModeWindowActive 表示本进程已请求接管——安全模式下不构建 window/rootVC，
/// 安全模式独立窗口由库经 willConnect 观察者以 UIWindow(windowScene:) 接管，
/// 为该 scene 的唯一界面。
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func sceneDidDisconnect(_ scene: UIScene) {
        window = nil
    }

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        // 门控：安全模式路径不构建首页（库独立窗口接管）。
        if ALLaunchGuard.shared.isSafeModeWindowActive { return }

        guard let windowScene = scene as? UIWindowScene else { return }
        // 正常启动：构建 window 与首页（自 AppDelegate 迁移）。
        let window = UIWindow(windowScene: windowScene)
        // UINavigationController 承载导航栏（HomeViewController 的"直接进入
        // 安全模式"DEBUG 入口配置在 navigationItem 上）。
        window.rootViewController = ExampleRootController(rootViewController: HomeViewController())
        window.makeKeyAndVisible()
        self.window = window

        #if DEBUG
        // 连续闪退演示（自 AppDelegate 迁移）：window 可见后调度，1 秒延迟
        // 保证崩溃发生在 5 秒存活窗口内且首页可见；安全模式路径上方已 return。
        BasicExampleCrashSimulator.shared.scheduleAutoCrashIfEnabled()
        #endif
    }
}

/// 首页是单列任务列表。半折叠时把导航栏和列表一起放在较宽敞的一侧。
private final class ExampleRootController: UIViewController {
    private let navigation: UINavigationController

    init(rootViewController: UIViewController) {
        navigation = UINavigationController(rootViewController: rootViewController)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        addChild(navigation)
        view.addSubview(navigation.view)
        navigation.didMove(toParent: self)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        var frame = view.bounds
        if #available(iOS 27.1, *),
           let fold = view.reservedRegions(kind: .division).first(where: { frame.intersects($0.frame) })?.frame {
            if fold.height > fold.width {
                let left = frame.divided(atDistance: fold.minX - frame.minX, from: .minXEdge).slice
                let right = frame.divided(atDistance: frame.maxX - fold.maxX, from: .maxXEdge).slice
                frame = left.width >= right.width ? left : right
            } else {
                let top = frame.divided(atDistance: fold.minY - frame.minY, from: .minYEdge).slice
                let bottom = frame.divided(atDistance: frame.maxY - fold.maxY, from: .maxYEdge).slice
                frame = top.height >= bottom.height ? top : bottom
            }
        }
        navigation.view.frame = frame
    }
}
