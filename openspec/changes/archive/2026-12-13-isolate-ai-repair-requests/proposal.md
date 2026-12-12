# Proposal

## Why

当前回归测试使用固定文件和类名，首个草稿合入后会阻断下一次修复。分支前缀查询也会把其他 Issue 误判为已处理。

## What Changes

- 为独立修复保留独立的 XCTest，隔离验证、发布路径和类名，不改写已有测试。
- 精确区分不同 Issue、失败提交和重复请求。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `continuous-delivery`：不同自动修复互不阻塞，保留已有的去重、复验和权限要求。

## Impact

限于机器人脚本、策略测试、隔离样例和使用文档；不改库、发布流程、令牌权限或模型。
