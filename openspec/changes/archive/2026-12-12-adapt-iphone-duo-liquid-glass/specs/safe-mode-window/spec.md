## MODIFIED Requirements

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

## ADDED Requirements

### Requirement: 进程窗口接管标志
只读 isSafeModeWindowActive SHALL 从首次请求接管起保持为真直至进程结束。

#### Scenario: 修复完成后新建窗口
- **WHEN** 修复成功使 isInSafeMode 复位后连接新场景
- **THEN** 接管仍有效且新窗口显示修复结果

#### Scenario: 宿主自管界面
- **WHEN** 关闭自动展示且未手动接管
- **THEN** 标志为假
