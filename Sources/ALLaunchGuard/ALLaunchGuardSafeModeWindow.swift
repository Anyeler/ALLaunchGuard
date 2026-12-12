import Foundation

/// 会话 ID 可跨连接复用。用对象身份区分新连接与迟到的旧连接通知。
final class SceneWindowRegistry<Scene: AnyObject, Window: AnyObject> {
    private(set) var windows: [String: (scene: Scene, window: Window)] = [:]

    @discardableResult
    func connect(_ scene: Scene, id: String, isApplication: Bool, make: () -> Window) -> Window? {
        guard isApplication, windows[id]?.scene !== scene else { return nil }
        let old = windows.updateValue((scene, make()), forKey: id)
        return old?.window
    }

    @discardableResult
    func disconnect(_ scene: Scene, id: String) -> Window? {
        guard windows[id]?.scene === scene else { return nil }
        return windows.removeValue(forKey: id)?.window
    }
}

#if canImport(UIKit)
import UIKit

/// 窗口随场景释放。修复会话跨场景保留，直到进程结束。
final class ALLaunchGuardSafeModeWindowCoordinator {
    private let registry = SceneWindowRegistry<UIWindowScene, UIWindow>()
    private var observers: [NSObjectProtocol] = []
    private var session: RepairSession?
    private var config = ALLaunchGuardConfig.default
    private weak var launchGuard: ALLaunchGuard?

    deinit {
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
    }

    func install(launchGuard: ALLaunchGuard) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard observers.isEmpty else { return }
        self.launchGuard = launchGuard
        config = launchGuard.uiConfig
        // 先订阅，再检查已连接场景，覆盖 didFinishLaunching 和运行中手动接管。
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: UIScene.willConnectNotification, object: nil, queue: .main) {
                [weak self] note in
                if let scene = note.object as? UIWindowScene { self?.attach(scene) }
            },
            center.addObserver(forName: UIScene.didDisconnectNotification, object: nil, queue: .main) {
                [weak self] note in
                guard let scene = note.object as? UIWindowScene else { return }
                self?.registry.disconnect(scene, id: scene.session.persistentIdentifier)?.isHidden = true
            }
        ]
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            attach(scene)
        }
    }

    private func attach(_ scene: UIWindowScene) {
        guard let launchGuard = launchGuard else { return }
        let id = scene.session.persistentIdentifier
        let old = registry.connect(scene, id: id, isApplication: scene.session.role == .windowApplication) {
            let shared = session ?? RepairSession(launchGuard: launchGuard)
            session = shared
            let window = UIWindow(windowScene: scene)
            window.windowLevel = .normal + 100
            window.rootViewController = ALLaunchGuardSafeModeViewController(session: shared, config: config)
            return window
        }
        old?.isHidden = true
        if let window = registry.windows[id]?.window, window.isHidden {
            window.makeKeyAndVisible()
        }
    }
}
#endif
