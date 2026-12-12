# safe-mode-ui Specification

## Purpose

定义安全模式菜单式修复页的 UI 行为契约：以可扩展动作列表（fixActions 数据源）呈现修复能力，用户点击单项才执行并得到明确的执行状态反馈，修复完成后获得重启提示；页面配置化（文案/颜色/提示语）且以 iOS 15 为最低支持版本。

## Requirements
### Requirement: 动作菜单列表展示
安全模式页 SHALL 以列表（UITableView）展示修复动作：每项含图标（SF Symbol，未提供时用默认图标）、标题；破坏性动作（isDestructive）SHALL 以警示样式（红色系）区分。列表数据源 SHALL 为 ALLaunchGuard.fixActions 的页面加载时快照（注册顺序即展示顺序，页面存续期间数据源变更不影响已展示列表）；fixActions 为空时 SHALL 自动提供内置退出动作（标题如"重置安全模式"，执行安全模式重置，破坏性警示样式），保证安全模式始终存在用户出口。

#### Scenario: 展示已注册动作
- **WHEN** 宿主注册 3 个动作（其一标记破坏性）并进入安全模式页面
- **THEN** 列表按注册顺序展示 3 项，破坏性项呈红色警示样式，未提供图标的项使用默认图标

#### Scenario: 空动作列表
- **WHEN** fixActions 为空进入安全模式页面（如宿主未注册动作或升级残留计数首启触发）
- **THEN** 列表自动展示内置"重置安全模式"动作，用户点击并执行成功后安全模式退出（reset），不再是无出口的纯空态

#### Scenario: 页面存续期间数据源变更
- **WHEN** 页面展示期间宿主重新赋值 fixActions
- **THEN** 已展示列表与可执行动作保持页面加载时快照一致，无行数与内容错位

### Requirement: 点击执行与状态反馈
用户点击动作项时 SHALL 立即进入执行态（spinner，防重复点击），调用库编排执行该动作；执行完成 SHALL 按结果反馈：成功 → 该项打勾（checkmark）并置灰不可再点；失败 → 该项呈失败标记且保持可点击（允许重试）。执行期间其他项 MUST NOT 被触发（串行，同一时间至多一个动作在执行）。

#### Scenario: 执行成功
- **WHEN** 用户点击动作 A，其 completion(true)
- **THEN** 该项显示成功打勾并置灰，其他项保持可点击

#### Scenario: 执行失败可重试
- **WHEN** 用户点击动作 B，其 completion(false)
- **THEN** 该项显示失败标记，用户可再次点击重试

#### Scenario: 执行中防连点
- **WHEN** 动作 A 执行中用户再次点击 A 或其他项
- **THEN** 不产生新的执行调用

### Requirement: 重启提示
页面 SHALL 在底部常驻展示重启提示文案（restartHint，默认"修复完成后，请退出应用重新打开"）；任一动作修复成功后提示 SHALL 强调（如高亮/加粗），页面 MUST NOT 自动关闭且 MUST NOT 在修复流程内自动调用 exit 终止进程。修复成功后，当配置允许进程终止（`allowRestartExit`，默认 true）时，页面 SHALL 展示"重启应用"按钮（文案可配 `restartButtonTitle`，默认"重启应用"）；用户点击该按钮 SHALL 先弹系统二次确认弹窗，确认后终止进程（exit(0)）——下次冷启动恢复正常流程。配置禁止（allowRestartExit = false）时按钮 SHALL 不展示（保留纯提示行为）。

#### Scenario: 修复成功后提示
- **WHEN** 任一动作修复成功
- **THEN** 底部重启提示强调展示，页面保持可见等待用户重启应用

#### Scenario: 一键重启
- **WHEN** 修复成功后"重启应用"按钮展示，用户点击并确认弹窗
- **THEN** 进程终止，用户下次打开 App 即恢复正常启动流程

#### Scenario: 关闭重启按钮
- **WHEN** 宿主配置 allowRestartExit = false 且修复成功
- **THEN** 不展示"重启应用"按钮，仅保留文字提示（兼容旧行为）

#### Scenario: 未修复前不可重启
- **WHEN** 尚无任何动作修复成功
- **THEN** "重启应用"按钮不展示（重启会再次进入安全模式，无意义且误导）

### Requirement: 页面配置
安全模式页文案与样式 SHALL 由配置对象提供：标题、正文、主题色沿用既有字段；修复按钮文案字段（fixButtonTitle）SHALL 移除并替换为重启提示文案（restartHint），构造参数带默认值。

#### Scenario: 自定义提示文案
- **WHEN** 宿主设置 restartHint 为自定义文案
- **THEN** 页面底部展示该自定义文案


### Requirement: iOS 15 UI 基线
安全模式页面的 UIKit 代码 MUST 以 iOS 15 为最低可用版本，并 SHALL 通过 iOS 15 deployment target 编译验证。

#### Scenario: iOS 15 编译
- **WHEN** 以 iOS 15 deployment target 编译库的 UIKit 分支
- **THEN** 编译通过，无 availability 错误

### Requirement: 跨窗口共享修复
所有接管窗口 SHALL 共用首次加载的动作快照与执行状态，动作执行中禁止其他修复与重启。

#### Scenario: 执行时断连
- **WHEN** 执行窗口断开后动作完成
- **THEN** 其他窗口与重连窗口同步结果，失败可重试，成功项不可重入，重启提示同步

### Requirement: 自适应修复页
页面 SHALL 避让系统遮挡，支持动态字体和滚动，折叠过程中保留进度、列表位置及确认弹窗。

#### Scenario: 折叠与分屏
- **WHEN** 遇到竖向或横向有效折痕
- **THEN** 分别左右或上下分隔说明与操作，空间不足时操作仍可滚动访问

#### Scenario: 无有效折痕
- **WHEN** 合拢或完全展开
- **THEN** 单列居中，宽度最多 640pt

### Requirement: 系统操作控件
按钮 SHALL 在 iOS 26 起使用原生突出玻璃样式，较早版本使用填充样式。

#### Scenario: 改变系统外观
- **WHEN** 切换深浅色、降低透明度或增强对比度
- **THEN** 提示与按钮保持可读，破坏性动作保留警示色
