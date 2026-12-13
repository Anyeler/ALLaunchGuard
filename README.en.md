# ALLaunchGuard

[简体中文](README.md) · English

[![Xcode 27.2+](https://img.shields.io/badge/Xcode-27.2%2B-147EFB)](https://developer.apple.com/xcode/)
[![Swift 5 language mode](https://img.shields.io/badge/Swift-5-orange)](https://swift.org)
[![iOS 15.0+](https://img.shields.io/badge/iOS-15.0%2B-blue)](https://developer.apple.com/ios/)
[![SPM compatible](https://img.shields.io/badge/SPM-compatible-brightgreen)](https://swift.org/package-manager/)
[![CocoaPods compatible](https://img.shields.io/badge/CocoaPods-compatible-brightgreen)](https://cocoapods.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

ALLaunchGuard helps users recover when an iOS app keeps crashing at launch. It counts launch attempts that never reach a healthy state. When the count reaches the threshold, your app skips normal startup and shows a recovery menu instead. Users can clear a cache or run an app-specific repair without reinstalling the app.

The library has no third-party runtime dependencies. You can use the built-in recovery window with UIKit or SwiftUI, or supply your own interface.

## Requirements

| Component | Requirement |
| --- | --- |
| iOS | 15.0+ |
| Xcode | 27.2+ |
| Swift language mode | 5 |

Xcode 27.2 is the minimum supported build environment. Repository CI pins Xcode 27.2 and the iOS 27.2 Simulator SDK for reproducible builds. The minimum deployment target remains iOS 15.0.

[Swift Package Index](https://swiftpackageindex.com/Anyeler/ALLaunchGuard) build results:
[![Swift version compatibility](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FAnyeler%2FALLaunchGuard%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/Anyeler/ALLaunchGuard)
[![Platform compatibility](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2FAnyeler%2FALLaunchGuard%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/Anyeler/ALLaunchGuard)

The built-in window requires the **UIScene lifecycle**. Configure a scene delegate in `UIApplicationSceneManifest` in your Info.plist, or use a SwiftUI `WindowGroup`. For multiple windows, enable `UIApplicationSupportsMultipleScenes`. Apps that create their only window in the app delegate must migrate before using automatic presentation.

Each application scene has a separate recovery window. External displays are excluded. All windows share the same actions and progress, including after a scene reconnects. While a repair is running, other repairs and restart controls are disabled. The UI uses Liquid Glass for the primary button on iOS 26+ and adjusts for folds and occlusions on iOS 27.1+.

## Installation

The examples use [release 2.1.0](https://github.com/Anyeler/ALLaunchGuard/releases/tag/2.1.0). Choose one package manager.

### Swift Package Manager

In Xcode, choose **File → Add Package Dependencies…**, enter `https://github.com/Anyeler/ALLaunchGuard.git`, and add the **ALLaunchGuard** product to your app target. Alternatively, add the package to your manifest:

```swift
dependencies: [
    .package(url: "https://github.com/Anyeler/ALLaunchGuard.git", from: "2.1.0")
]
```

### CocoaPods

Add this line to the app target in your Podfile and run `pod install`:

```ruby
pod 'ALLaunchGuard', :git => 'https://github.com/Anyeler/ALLaunchGuard.git', :tag => '2.1.0'
```

## Quick start: UIKit

Register recovery actions **before** calling `start()`. Call it on the main thread before any normal initialization, including third-party SDKs. If it returns `true`, return from the launch delegate immediately. In each scene, check whether the library has requested control of the window before creating your normal interface.

```swift
import UIKit
import ALLaunchGuard

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        let launchGuard = ALLaunchGuard.shared
        launchGuard.fixActions = [
            ALLaunchGuardClearCacheAction(title: "Clear cache")
        ]
        if launchGuard.start() { return true }

        // Initialize the app's normal services here.
        return true
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard !ALLaunchGuard.shared.isSafeModeWindowActive,
              let scene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: scene)
        window.rootViewController = HomeViewController() // Your app's root controller.
        window.makeKeyAndVisible()
        self.window = window
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        window = nil
    }
}
```

**Use the right flag for each decision.** A successful repair clears `isInSafeMode`, but `isSafeModeWindowActive` stays true for the rest of the process. It is also true while the library waits for a scene to connect. This prevents a new window from opening a home screen whose services never started. The recovery screen stays visible until the user quits and reopens the app.

### Observe the recovery lifecycle

Set `ALLaunchGuard.shared.delegate = self` before `start()` in your app delegate. The delegate is held weakly.

```swift
extension AppDelegate: ALLaunchGuardDelegate {
    func launchGuardDidEnterSafeMode(_ launchGuard: ALLaunchGuard) {
        // Record entry into safe mode.
    }

    func launchGuardDidExitSafeMode(_ launchGuard: ALLaunchGuard) {
        // reset() cleared the recovery state.
    }

    func launchGuard(
        _ launchGuard: ALLaunchGuard,
        didFinishFixAction action: ALLaunchGuardFixAction,
        success: Bool
    ) {
        // Record the result. Failed actions can be retried.
    }
}
```

### Inspect state or test the UI

`shouldEnterSafeMode` reads persisted state without incrementing the counter. It does not account for the next launch attempt, so use the return value of `start()` for the final startup decision.

```swift
#if DEBUG
// For testing only. This also persists the safe-mode flag.
ALLaunchGuard.shared.enterSafeModeForTesting()
#endif
```

## How launch detection works

The counter tracks **attempts**, not crash reports. With the default threshold of 3, the third launch opens safe mode if the first two ended before the app confirmed a successful launch.

1. If `safeModeActive` was already set, `start()` goes straight to safe mode without incrementing the counter or scheduling a timer.
2. Otherwise, it discards the previous count if the last session entered the background or the recorded uptime exceeds the current system uptime (indicating a reboot).
3. It clears the background flag, records the current uptime and increments the count. If the new count reaches `crashThreshold`, the library persists the safe-mode flag and skips normal startup.
4. On a normal launch, a main-queue timer clears the count after `survivalTimeout` seconds. A blocked main thread delays that confirmation. Both the session generation and the launch timestamp must match before the timer can clear the count.

Call `markLaunchSuccessful()` if your app reaches a reliable milestone sooner. Repeated calls are safe. A normal termination notification also clears the count. **Clearing the count does not exit safe mode.** A successful repair or an explicit `reset()` clears the persistent flag.

### Limits of the heuristic

- The background flag stays set if the app returns to the foreground. A crash shortly after that transition may go uncounted.
- Storage writes are separate. An interruption between clearing the background flag and writing the timestamp can lead to an extra counted attempt.
- On iOS 15 and 16, a prewarmed process that reaches `start()` and then terminates without a background notification can look like a failed launch.

## Configuration

Set these properties on `ALLaunchGuard.shared` before calling `start()`.

| Property | Default | Purpose |
| --- | --- | --- |
| `crashThreshold` | `3` | Number of attempts, including the current one, that triggers safe mode. |
| `survivalTimeout` | `5` | Seconds until a normal launch is confirmed automatically. |
| `fixActions` | `[]` | Recovery actions in display order. |
| `safeModeLaunchTasks` | `[]` | Minimal setup needed only in safe mode. |
| `delegate` | `nil` | Weak reference for lifecycle and repair callbacks. |
| `uiConfig` | `.default` | Text, tint and presentation settings. |

The default menu text is in Chinese. To customize the main labels and action titles for an English-speaking audience:

```swift
let launchGuard = ALLaunchGuard.shared
launchGuard.uiConfig = ALLaunchGuardConfig(
    title: "The app couldn’t start",
    message: "Choose a repair to try before reopening the app.",
    restartHint: "After the repair, quit the app and open it again.",
    restartButtonTitle: "Quit app",
    allowRestartExit: true,
    tintColor: .systemOrange,
    autoPresent: true
)
launchGuard.fixActions = [ALLaunchGuardClearCacheAction(title: "Clear cache")]
```

Set `autoPresent` to `false` to manage presentation yourself. When `start()` returns `true`, either call `activateSafeModeWindow()` to request the built-in window or show your own recovery interface. In the latter case, track the startup decision yourself: `isSafeModeWindowActive` only reflects a request for the library's window.

### What “restart” means

After a successful repair, the built-in button asks for confirmation and calls `exit(0)`. It does **not** relaunch the app. Users must open it again. To avoid programmatic exit, set `allowRestartExit` to `false` **and** omit `ALLaunchGuardRestartAction` from the menu. The hint remains visible.

## Recovery actions

The built-in UI takes a snapshot of `fixActions` for the recovery session. Every scene uses that same list and can run only one action at a time across all windows.

| Action | Behavior |
| --- | --- |
| `ALLaunchGuardClosureAction` | Wraps a closure for a small app-specific repair. |
| `ALLaunchGuardClearCacheAction` | Clears the contents of the app's Caches directory. |
| `ALLaunchGuardClearAllCacheAction` | Performs a destructive cleanup of the sandbox. Review the scope below. |
| `ALLaunchGuardResetSafeModeAction` | Clears safe mode without repairing app data. Provided automatically when the list is empty. |
| `ALLaunchGuardRestartAction` | Optional, independent menu action. Reports success and then exits. Place it last if used. |

### Write a custom repair

Choose a specific piece of state that could prevent startup. For example, if restoring the last open screen can cause a crash, remove only that preference:

```swift
import Foundation
import ALLaunchGuard

final class ForgetLastScreen: ALLaunchGuardFixAction {
    let title = "Forget the last open screen"
    let iconSystemName: String? = "arrow.uturn.backward"

    func perform(completion: @escaping (Bool) -> Void) {
        UserDefaults.standard.removeObject(forKey: "lastOpenScreen")
        completion(true)
    }
}

ALLaunchGuard.shared.fixActions = [
    ForgetLastScreen(),
    ALLaunchGuardClearCacheAction(title: "Clear cache")
]
```

Set `isDestructive` to `true` for actions that can cause data loss. Move slow work off the main thread and call `completion` **exactly once**, on any queue. Pass `false` to keep safe mode active and allow a retry.

If you build your own interface, call `launchGuard.perform(action, completion:)` and prevent overlapping requests yourself. The library runs the action on the calling thread, then handles its result on the main queue. On success, it calls `reset()` before notifying the delegate and invoking your completion.

### Deep cleanup can delete app data

`ALLaunchGuardClearAllCacheAction` protects `Documents`, `Library` and `SystemData` by default. It clears the contents of `tmp`, `.Trash` and `Library/Caches`, and **deletes other unprotected top-level items**, including entire directories. Protect any custom data directories before you offer this option:

```swift
let deepCleanup = ALLaunchGuardClearAllCacheAction(
    title: "Deep clean",
    protectedTopLevelItems:
        ALLaunchGuardClearAllCacheAction.defaultProtectedTopLevelItems + ["MyAppData"]
)
```

Protecting `Library` does not preserve its Caches directory contents. Cleanup runs on a background queue. Missing items are harmless, but a partial failure reports `false` and does not restore files already removed.

## Custom storage

`UserDefaultsLaunchGuardStorage` uses `UserDefaults.standard` by default. To change the backing store, implement `ALLaunchGuardStorage` with four read/write properties:

| Property | Type | Initial value |
| --- | --- | --- |
| `consecutiveCrashCount` | `Int` | `0` |
| `lastLaunchMarkUptime` | `TimeInterval?` | `nil` |
| `lastLaunchDiedInBackground` | `Bool` | `false` |
| `safeModeActive` | `Bool` | `false` |

Create an instance with `ALLaunchGuard(storage: yourStorage)`. Retain it for the lifetime of the process and use that same instance instead of `.shared` in every scene. Persist all four fields across launches and synchronize any access outside the library. An in-memory implementation is useful for isolated tests.

## Startup coordinators

If you use a coordinator such as MPLaunch, call `start()` before creating the launch session or running app-level tasks. Check `isSafeModeWindowActive` before running scene-level tasks. The library does not depend on a coordinator.

Register any setup essential for recovery in `safeModeLaunchTasks` before calling `start()`:

```swift
ALLaunchGuard.shared.safeModeLaunchTasks = [
    { NSLog("Starting recovery") }
]
```

These tasks run synchronously on the main thread in registration order, before the entry callback and window presentation. With `.shared` they run once per process, not once per scene. Keep them short and independent of normal startup services. A task that reproduces the original crash can prevent recovery.

## SwiftUI

Use `App.init` for the startup decision. With automatic presentation enabled, render a placeholder instead of constructing your normal view hierarchy while the recovery window is active.

```swift
import SwiftUI
import ALLaunchGuard

@main
struct MyApp: App {
    init() {
        let launchGuard = ALLaunchGuard.shared
        launchGuard.fixActions = [
            ALLaunchGuardClearCacheAction(title: "Clear cache")
        ]
        if launchGuard.start() { return }

        // Initialize normal services here.
    }

    var body: some Scene {
        WindowGroup {
            if ALLaunchGuard.shared.isSafeModeWindowActive {
                EmptyView()
            } else {
                ContentView() // Your app's home screen.
            }
        }
    }
}
```

If you use `@UIApplicationDelegateAdaptor`, the app delegate still receives launch callbacks. Check `isSafeModeWindowActive` there too before starting any normal services.

## Threading

- Call `start()`, `markLaunchSuccessful()` and `reset()` on the main thread. Debug builds assert this requirement.
- You can read the three state flags from any thread. Access to configuration properties is synchronized, but set them before startup so the first decision sees the complete configuration.
- `activateSafeModeWindow()` installs windows immediately on the main thread or schedules installation on the main queue when called from another thread. Repeated requests do not duplicate a scene's window.

## Example

Open [BasicExample](Examples/BasicExample) in Xcode or build it from the repository root:

```bash
xcodebuild -project Examples/BasicExample/BasicExample.xcodeproj \
  -scheme BasicExample -destination 'generic/platform=iOS Simulator' build
```

In a Debug build, enable the repeated launch crash switch (`模拟连续启动闪退`). Relaunch after each simulated crash. The third attempt should show the recovery menu instead of the home screen. Run a repair, quit and reopen the app to verify normal startup. To inspect the menu directly, use `直接进入安全模式`.

## Migrating from 1.x

A stored count just below the threshold can trigger safe mode on the first launch after upgrading because the current attempt counts. Register at least one useful repair before calling `start()`.

- Replace `fixButtonTitle` with `restartHint` for instructions after a repair.
- Remove uses of `ALLaunchGuardViewController` and `presentSafeModeUIIfNeeded(fixHandler:)`. Move the old handler into an `ALLaunchGuardClosureAction` or a custom action and register it in `fixActions`.
- Use the Boolean result of `start()` to skip normal startup. Automatic confirmation after five seconds replaces the need to always call `markLaunchSuccessful()`.
- For 2.1.0, use the UIScene lifecycle for the built-in window and check `isSafeModeWindowActive` when connecting each scene.

## License

ALLaunchGuard is available under the [MIT license](LICENSE).
