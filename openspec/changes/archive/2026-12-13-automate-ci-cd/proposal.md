# Proposal

## Why

合入 #6 后，库依赖 Xcode 27.2，但仓库没有自动构建检查，也没有可重复的版本发布流程。现有 Codex 能评审 PR，缺少从缺陷到可审阅修复的自动流程。

## What Changes

- 公开仓库使用 GitHub 免费标准托管机，PR、主分支和手动运行共用单测、编译、示例和分发检查。
- 维护者从主分支预演或确认发布，生成与 podspec 一致的版本标签、GitHub Release、说明及可校验产物，支持 SwiftPM 与 CocoaPods 按 Git 标签安装。
- 保留现有 Codex 自动评审；在主分支 CI 失败、维护者标记缺陷或发送 Issue 修复指令时生成受限补丁，验证通过后提草稿 PR，失败时保留诊断，不自动合并。

## Capabilities

### New Capabilities

- `continuous-delivery`：定义仓库变更从检查、自动修复、评审到版本交付的行为与权限边界。

### Modified Capabilities

无。沿用现有平台基线和私有示例排除要求。

## Impact

涉及 GitHub Actions、仓库机器人权限、校验脚本和接入文档。不修改库 API、当前版本或已发布内容，不购买机器或 AI 服务。仅维护者明确确认后才发布特定版本。
