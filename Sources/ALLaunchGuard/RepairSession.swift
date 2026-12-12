import Foundation

/// 仅在主线程访问。首个窗口确定快照，后续窗口读取相同的动作和结果。
final class RepairSession: NSObject {
    enum State { case idle, running, success, failed }

    static let changed = Notification.Name("ALLaunchGuard.RepairSession.changed")

    private weak var launchGuard: ALLaunchGuard?
    private(set) lazy var actions: [ALLaunchGuardFixAction] = {
        let snapshot = launchGuard?.fixActions ?? []
        return snapshot.isEmpty ? [ALLaunchGuardResetSafeModeAction()] : snapshot
    }()
    private(set) lazy var states = Array(repeating: State.idle, count: actions.count)

    var isRunning: Bool { states.contains(.running) }
    var hasSuccess: Bool { states.contains(.success) }
    var canRestart: Bool { hasSuccess && !isRunning }

    init(launchGuard: ALLaunchGuard) {
        self.launchGuard = launchGuard
    }

    func run(_ index: Int) {
        guard let launchGuard = launchGuard, states.indices.contains(index), !isRunning,
              states[index] != .success else { return }

        update(index, to: .running)
        launchGuard.perform(actions[index]) { [weak self] success in
            self?.update(index, to: success ? .success : .failed)
        }
    }

    private func update(_ index: Int, to state: State) {
        states[index] = state
        NotificationCenter.default.post(name: Self.changed, object: self)
    }
}
