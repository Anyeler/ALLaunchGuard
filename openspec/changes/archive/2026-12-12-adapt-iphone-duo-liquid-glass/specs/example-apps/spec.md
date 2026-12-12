## ADDED Requirements

### Requirement: 示例多窗口适配
两个示例 SHALL 支持横竖屏、多场景和自适应尺寸，按接管标志分流，使用系统按钮样式。MPLaunch 示例仅保存在本地。

#### Scenario: 正常启动多个窗口
- **WHEN** 同一进程打开两个场景
- **THEN** 每个场景独立持有正常窗口，连续崩溃模拟每个进程最多调度一次

#### Scenario: 修复后连接
- **WHEN** 接管后完成修复并在同一进程再次连接
- **THEN** 跳过首页及正常启动编排
