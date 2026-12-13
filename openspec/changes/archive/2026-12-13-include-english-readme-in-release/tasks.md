# Tasks

## 1. 双语源码包

- [x] 1.1 在 `ci/test_release.py` 中独立验证压缩包版本根目录的两份 README 和双向相对链接，先运行 `python3 -m unittest discover -s ci -p test_release.py` 确认旧清单因缺英文文档失败。
- [x] 1.2 在 `ci/release.py` 的打包清单中显式加入 `README.en.md`，重跑发布测试确认文档、互链、路径和 SHA-256 检查通过。
- [x] 1.3 运行 `bash ci/policy.sh` 并检查生成的源码包，确认无私有示例或本地工具目录。

## Workflow follow-up

- 同步规范并归档变更，提交到 CR #8。
- 确认最新提交的 CI 与 Codex Code Review 均通过、无待解决意见且无冲突后合入；不触发版本发布。
