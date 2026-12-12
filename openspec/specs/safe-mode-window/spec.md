# safe-mode-window Specification

## Purpose

定义安全模式界面接管能力：当检测到启动崩溃循环进入安全模式且宿主跳过正常启动流程时，库以独立 UIWindow 接管显示安全模式菜单页，覆盖或替代任何既有界面，并具备 scene 就绪等待，确保用户始终能看到修复入口。

## Requirements
### Requirement: 独立窗口接管显示
安全模式激活且展示样式为专用窗口（默认）时，系统 SHALL 创建独立 UIWindow（windowLevel 高于常规窗口），以菜单式安全模式页为 rootViewController 并设为 key window 可见——不依赖宿主是否构建了自己的 window/root VC。

#### Scenario: 宿主跳过自身界面构建
- **WHEN** 宿主在启动入口返回 true 跳过全部启动任务（未创建任何 window/root VC），安全模式以窗口方式展示
- **THEN** 独立 UIWindow 成为 key window，菜单式安全模式页为唯一可见界面

#### Scenario: 宿主漏分流时覆盖兜底
- **WHEN** 宿主未按约定分流、正常构建了 root 页面，安全模式窗口展示
- **THEN** 安全模式窗口因更高 windowLevel 覆盖宿主界面之上

### Requirement: Scene 绑定与延迟挂载
自动和显式接管 SHALL 仅为每个应用 UIWindowScene 创建一个独立窗口。主线程同步监听连接和断开，处理已经连接的应用场景，不使用屏幕尺寸降级或超时。

#### Scenario: SceneDelegate 生命周期早期触发
- **WHEN** 在首个场景连接前请求接管，任意长等待后收到连接通知
- **THEN** 等待期间没有无场景窗口，连接后立即挂载，重复请求或通知保持幂等

#### Scenario: scene manifest 存在但 scene 延迟连接
- **WHEN** 场景在五秒后才连接
- **THEN** 持续等待，连接时只创建绑定场景的窗口

#### Scenario: 经典 AppDelegate 生命周期
- **WHEN** 只有传统 AppDelegate 且始终没有应用场景
- **THEN** 接管请求保持等待，宿主须迁移到 UIScene 才能使用内置窗口

#### Scenario: 多个应用窗口
- **WHEN** 两个应用场景和外接屏幕场景已连接
- **THEN** 仅两个应用场景各显示一个安全页

#### Scenario: 已挂载 scene 被系统断连后重连
- **WHEN** 某场景断开并重新连接
- **THEN** 释放断开窗口，重连时根据共享进度重建该页，其他窗口继续显示

### Requirement: 展示样式配置
安全模式激活且自动展示开启时，系统 SHALL 始终以独立 UIWindow 接管安全模式界面。配置对象不得提供在宿主 root 上 present 的展示样式，库不得保留该展示路径。

#### Scenario: 自动展示安全模式
- **WHEN** 安全模式激活且 autoPresent 为 true
- **THEN** 系统创建独立 UIWindow 接管界面，不依赖宿主是否已经构建 root view controller

#### Scenario: 配置回退旧样式
- **WHEN** 宿主尝试配置已移除的 present-on-root 展示样式
- **THEN** 该展示样式不再是库的公开 API，宿主必须迁移至独立 UIWindow 接管

### Requirement: 显式接管入口与窗口生命周期
系统 SHALL 提供显式接管方法（如宿主在 return 前手动调用）；窗口 SHALL 被强持有防释放；安全模式激活期间窗口 MUST NOT 自动关闭（等待用户执行修复并手动重启应用）；修复动作执行不依赖窗口状态。

#### Scenario: 手动接管
- **WHEN** 宿主在 didFinishLaunching 中调用显式接管方法
- **THEN** 安全模式窗口展示（与自动展示幂等，不重复创建）

#### Scenario: 窗口持续可见
- **WHEN** 安全模式页停留期间（无论是否已有动作修复成功）
- **THEN** 窗口保持可见直到进程结束（用户重启），不自动 dismiss

### Requirement: iOS 15 窗口 API 基线
窗口与 scene 相关代码 MUST 以 iOS 15 作为最低可用版本，并 SHALL 通过 iOS 15 deployment target 编译验证。独立窗口展示路径不得保留用于 iOS 14 的运行时 API 可用性分支。

#### Scenario: iOS 15 deployment target 编译
- **WHEN** 以 iOS 15 deployment target 编译 UIKit 分支
- **THEN** 编译通过，且不存在用于 iOS 14 的运行时 API 可用性分支

### Requirement: 进程窗口接管标志
只读 isSafeModeWindowActive SHALL 从首次请求接管起保持为真直至进程结束。

#### Scenario: 修复完成后新建窗口
- **WHEN** 修复成功使 isInSafeMode 复位后连接新场景
- **THEN** 接管仍有效且新窗口显示修复结果

#### Scenario: 宿主自管界面
- **WHEN** 关闭自动展示且未手动接管
- **THEN** 标志为假
