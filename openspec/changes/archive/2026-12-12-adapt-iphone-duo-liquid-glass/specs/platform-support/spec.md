## ADDED Requirements

### Requirement: 构建与窗口接入要求
文档 SHALL 声明使用 Xcode 27.2 起、Swift 5 模式、最低 iOS 15，内置窗口要求 UIScene 生命周期。

#### Scenario: 集成选择
- **WHEN** 宿主通过 SPM 或 CocoaPods 集成
- **THEN** 可在 iOS 15 部署目标编译，按运行系统版本启用玻璃和折叠区域 API
