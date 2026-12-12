import XCTest
@testable import ALLaunchGuard

final class ALLaunchGuardSafeModeWindowMountTests: XCTestCase {
    func testWaitForApplicationScenesAndReconnect() {
        let registry = SceneWindowRegistry<NSObject, NSObject>()
        let first = NSObject(), second = NSObject(), replacement = NSObject()
        var creates = 0
        func connect(_ scene: NSObject, _ id: String, application: Bool = true) {
            registry.connect(scene, id: id, isApplication: application) {
                creates += 1
                return NSObject()
            }
        }
        connect(first, "external", application: false)
        XCTAssertEqual(creates, 0)
        connect(first, "a")
        connect(first, "a")
        connect(second, "b")
        XCTAssertEqual(creates, 2)
        let original = registry.windows["a"]?.window
        connect(replacement, "a")
        XCTAssertFalse(original === registry.windows["a"]?.window)
        registry.disconnect(first, id: "a")
        XCTAssertEqual(registry.windows.count, 2)
        registry.disconnect(replacement, id: "a")
        XCTAssertEqual(registry.windows.count, 1)
        connect(replacement, "a")
        XCTAssertEqual(creates, 4)
    }

    func testResetPreservesTakeover() {
        let guardInstance = ALLaunchGuard(storage: MockStorage(), crashThreshold: 1)
        guardInstance.uiConfig.autoPresent = false
        XCTAssertTrue(guardInstance.start())
        XCTAssertFalse(guardInstance.isSafeModeWindowActive)
        guardInstance.requestWindowTakeover()
        guardInstance.reset()
        XCTAssertFalse(guardInstance.isInSafeMode)
        XCTAssertTrue(guardInstance.isSafeModeWindowActive)
    }

    func testSharedRepairSession() {
        let instance = ALLaunchGuard(storage: MockStorage(), crashThreshold: 3)
        let first = MockFixAction(), second = MockFixAction()
        instance.fixActions = [first, second]
        let session = RepairSession(launchGuard: instance)
        XCTAssertEqual(session.actions.count, 2)
        instance.fixActions = []
        func run(_ index: Int, expecting state: RepairSession.State) {
            let finished = expectation(description: "完成修复")
            let observer = NotificationCenter.default.addObserver(
                forName: RepairSession.changed, object: session, queue: nil
            ) { _ in
                if !session.isRunning { finished.fulfill() }
            }
            session.run(index)
            session.run(1 - index)
            XCTAssertTrue(session.isRunning)
            XCTAssertFalse(session.canRestart)
            wait(for: [finished], timeout: 2)
            NotificationCenter.default.removeObserver(observer)
            XCTAssertEqual(session.states[index], state)
        }
        first.result = false
        run(0, expecting: .failed)
        XCTAssertFalse(session.canRestart)
        first.result = true
        run(0, expecting: .success)
        XCTAssertTrue(session.canRestart)
        session.run(0)
        XCTAssertEqual(first.performCount, 2)
        XCTAssertEqual(second.performCount, 0)
        run(1, expecting: .success)
        XCTAssertEqual(second.performCount, 1)
        XCTAssertTrue(RepairSession(launchGuard: instance).actions.first is ALLaunchGuardResetSafeModeAction)
    }

    func testNarrowPaneUsesLargerSide() {
        let safe = CGRect(x: 100, y: 25, width: 350, height: 290)
        let fold = CGRect(x: 142, y: 0, width: 12, height: 350)
        let layout = RepairLayout(safe: safe, division: fold, occlusions: [])
        XCTAssertNil(layout.intro)
        XCTAssertEqual(layout.actions, CGRect(x: 154, y: 25, width: 296, height: 290))
    }

    func testSnapshotAtFirstLoad() {
        let instance = ALLaunchGuard(storage: MockStorage(), crashThreshold: 3)
        let session = RepairSession(launchGuard: instance)
        instance.fixActions = [MockFixAction(), MockFixAction()]
        XCTAssertEqual(session.states.count, 2)
        instance.fixActions = []
        XCTAssertEqual(session.actions.count, 2)
    }

    func testSafePanes() {
        let safe = CGRect(x: 12, y: 25, width: 900, height: 600)
        let flat = RepairLayout(safe: safe, division: nil, occlusions: [])
        XCTAssertEqual(flat.actions.width, 640)
        XCTAssertEqual(flat.actions.midX, safe.midX)
        XCTAssertNil(flat.intro)
        let book = RepairLayout(safe: safe, division: CGRect(x: 440, y: 0, width: 20, height: 700), occlusions: [])
        XCTAssertEqual(book.intro?.maxX, 440)
        XCTAssertEqual(book.actions.minX, 460)
        let laptop = RepairLayout(safe: safe, division: CGRect(x: 0, y: 300, width: 950, height: 24), occlusions: [])
        XCTAssertEqual(laptop.intro?.maxY, 300)
        XCTAssertEqual(laptop.actions.minY, 324)
        let camera = CGRect(x: 880, y: 80, width: 40, height: 35)
        let small = RepairLayout(safe: CGRect(x: 680, y: 25, width: 232, height: 550),
                                 division: nil, occlusions: [camera])
        XCTAssertFalse(small.actions.intersects(camera))
        XCTAssertEqual(small.actions.minX, 680)
    }
}
