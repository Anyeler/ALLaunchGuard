# Proposal

## Why

CR #8 新增中英文 README 互链，但下载 Release 自定义源码包的用户无法从中文页打开英文版，因为压缩包只包含中文 README。

## What Changes

- 预演和正式发布的源码包在同一目录提供中英文 README。
- 独立验证压缩包中的双语文档，避免因打包清单遗漏而误判测试通过。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `continuous-delivery`：明确 Release 源码包的双语文档交付要求。

## Impact

仅涉及 `ci/release.py` 和 `ci/test_release.py`，不改变库 API、发布触发条件、已有标签或历史发布附件。
