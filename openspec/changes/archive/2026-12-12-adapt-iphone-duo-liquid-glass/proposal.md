# Proposal

## Why
单个全屏窗口无法覆盖多个应用 Scene，固定尺寸的修复页在折叠或分屏时可能遮挡关键操作。

## What Changes
- **BREAKING** 安全窗口要求 UIScene 生命周期，移除基于屏幕的降级路径，构建使用 Xcode 27.2 起。
- 应用 Scene 共享修复状态，新增只读 isSafeModeWindowActive 供宿主分流。
- 按系统保留区域自适应布局，操作按钮采用原生 Liquid Glass。

## Capabilities

### New Capabilities
无。

### Modified Capabilities
- `safe-mode-window`：按应用 Scene 接管与重连。
- `safe-mode-ui`：共享动作、折痕避让与系统控件。
- `platform-support`：工具链和运行基线。
- `example-apps`：横屏、多窗口和单次调度。

## Impact
影响 UIKit 宿主、SwiftUI 接入文档和示例。MPLaunch 示例仅在本地更新。
