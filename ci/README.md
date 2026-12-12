# 持续交付

公开仓库使用 GitHub 标准托管机，不依赖个人 Mac。PR、main 推送和 Actions → CI → Run workflow 均只读；同一 PR 新提交会取消旧检查。本地在仓库根目录执行：

- `bash ci/check.sh`：Xcode 27.2、iOS Simulator SDK 27.2、CocoaPods。校验分发元数据与 Git 清单，跑 SwiftPM 单测、库及 BasicExample 双配置编译并核对产物最低系统版本。
- `bash ci/policy.sh`：Python 3、Ruby、actionlint 1.7.12（本地请安装并加入 PATH；Linux x64 CI 自动下载并校验）。检查工作流与自动化策略。

## 发布（仅维护者）

1. 在独立 PR 同步提升 podspec 的 `s.version` 和 README 的两个安装版本，合入 main。版本是无 v 前缀的 X.Y.Z，必须比已有标签及 Release 更高。
2. Actions → Release → Run workflow，选择 main，输入版本，保持 publish 关闭。等待 prepare 和 checks 全部成功再下载 preview；解压后执行 `shasum -a 256 -c SHA256SUMS`。只读脚本也可在干净的 main 根目录运行 `python3 -B ci/release.py 2.1.0 "$(mktemp -d)"`（需 gh 登录，示例版本须尚未发布）。
3. 确认 main 未变化后重新运行，明确勾选 publish。会重新检查、按提交重建同一源码包并校验 main，创建不可覆盖的版本标签、自动说明和带 SHA-256 的附件。普通合并不会发布。SwiftPM 和 CocoaPods 均从该 Git 标签安装（见根 README），不推送 Trunk。
4. 中断时先核对 Actions 日志、标签 SHA、草稿/公开 Release 和附件摘要。没有标签才可重跑；若已有标签，禁止移动或删除，确认提交正确后由维护者用同一提交的预演附件手动补齐 Release；提交错误则另升版本。

## AI 修复

分支按完整 Issue 编号或失败提交 SHA 去重，例如 #12 不会阻塞 #1。生成、验证和提交作业统一使用 GitHub 运行编号命名 `AIRegressionTests<编号>.swift` 及测试类，模型不能选择测试路径。命名冲突时停止，旧测试原样保留。每次验证只认可本次断言的失败和修复结果，然后再跑全套检查。

在一个打开的普通 Issue 写清出错的库文件名、复现条件和预期结果。具有写权限的维护者添加 `ai-fix` 标签，或单独新评论 `/ai-fix` 或 `@github-actions[bot] fix`（文本指令，不是另一个账号）。最新 main 推送的 CI 失败也会尝试修复；不处理 PR 评论、fork 运行、机器人或无写权限触发者/重跑者。同一 Issue 或失败 SHA 只提一次草稿，已存在分支或关闭的 PR 也会拦截；再次尝试前请检查 Actions → AI repair 的失败步骤和已有分支。

Linux 临时机校验并运行固定的 Qwen2.5-Coder-1.5B-Instruct Q4_K_M 与 llama.cpp，CPU 推理限 300 秒，不向推理服务传代码或使用付费 API。它适合单文件小错误。给出 Swift 文件名、行号和可直接运行的 `XCTAssertEqual(实际值, 预期值)` 可提高复现概率。不可复现、编译失败、超时、越界或验证失败不会提 PR。

本地运行 `bash ci/fixture.sh --validator-only`，用固定补丁在含旧测试的临时包里连续修复加法和乘法。两次都应先失败再通过，最后 3 项测试全部通过。GitHub 的 Model smoke test 用真实模型生成这两份补丁。

只读生成 → 独立无密钥 Xcode 作业先红后绿并重跑完整 Apple 检查 → 独立写入作业复核权限、摘要、文件和 main，使用 Git 数据 API 创建分支及草稿，不执行生成代码。写入依赖仓库 Settings → Actions → General 的创建/批准 PR 组合开关，默认令牌仍只读，不调用批准、合并或发布接口。创建分支后提单失败时请人工检查该分支。机器人令牌不保证再次触发 CI，请核对草稿内的验证链接，人工复核并按 AGENTS.md 完成 OpenSpec，再转正式评审。

## 云端评审

已接入 Codex 的仓库在非草稿 PR 创建或转正时按集成设置自动评审，也可评论 `@codex review` 请求复查。规则见 AGENTS.md；本机可关机。请确认回复对应最新提交；没有回复不等于通过。Codex 使用已有账户额度，独立于免费 Actions 机器及上述开源修复模型。
