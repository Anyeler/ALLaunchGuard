# continuous-delivery Specification

## Purpose

定义公开库在代码变更、缺陷修复和版本交付时应自动提供的质量检查、评审反馈及可复现分发结果，限制机器费用、机器人权限和发布副作用。

## Requirements

### Requirement: 免费托管的持续集成
公开仓库 SHALL 在标准免费托管机上检查 PR、主分支更新和手动指定的提交，向维护者展示每个阶段的结果。

#### Scenario: 验证待合入变更
- **WHEN** 创建或更新 PR 或向主分支推送
- **THEN** 运行全部单元测试，编译库与 BasicExample 的 Debug、Release，检查 iOS 15.0 基线、Swift 5、分发配置及私有文件排除；任一失败则检查不通过

#### Scenario: 外部贡献
- **WHEN** 来自 fork 的 PR 获准运行
- **THEN** 检查不获得写权限或发布密钥，不依赖本地私有示例

### Requirement: 版本发布
维护者 SHALL 能预演发布并显式确认从验证过的主分支提交发布唯一版本；普通合并不得发布。

#### Scenario: 预演与拒绝
- **WHEN** 未确认发布、版本与 podspec 不匹配、版本重复、分支错误或验证失败
- **THEN** 不创建或改写标签和正式发布，明确区分预演成功与输入或检查失败

#### Scenario: 确认发布
- **WHEN** 维护者明确确认新的有效版本且全部检查通过
- **THEN** 版本标签指向被验证的提交，GitHub Release 提供变更说明、库源码包和校验值；SwiftPM 和 CocoaPods 使用同一 Git 标签

### Requirement: 自动修复与评审
系统 SHALL 将符合条件的缺陷转换为可审查的修复建议，并对进入正式评审的 PR 提供 AI 代码评审；机器人不得自批或自动合并。

#### Scenario: 有可验证的修复
- **WHEN** 最新主分支 CI 失败，或有写权限的维护者为打开的缺陷添加 ai-fix 标签、在 Issue 新评论中单独发送 `/ai-fix` 或 `@github-actions[bot] fix`
- **THEN** 自动尝试生成补丁，在隔离环境复现并复验，成功后创建关联问题或失败运行的草稿 PR，重复触发不重复提单

#### Scenario: 无效或越权请求
- **WHEN** 请求来自未授权者，或生成结果越界、不可验证、验证失败或基线已过时
- **THEN** 不提交修复，不发布版本，提供跳过或失败原因

#### Scenario: 正式评审
- **WHEN** PR 创建为非草稿或由草稿转为待评审
- **THEN** 可查看对应提交的 AI 评审状态与结果，不将尚未运行的评审当作通过
