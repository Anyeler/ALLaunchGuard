## MODIFIED Requirements

### Requirement: 版本发布
维护者 SHALL 能预演发布并显式确认从验证过的主分支提交发布唯一版本；普通合并不得发布。

#### Scenario: 预演与拒绝
- **WHEN** 未确认发布、版本与 podspec 不匹配、版本重复、分支错误或验证失败
- **THEN** 不创建或改写标签和正式发布，明确区分预演成功与输入或检查失败

#### Scenario: 确认发布
- **WHEN** 维护者明确确认新的有效版本且全部检查通过
- **THEN** 版本标签指向被验证的提交，GitHub Release 提供变更说明、库源码包和校验值；SwiftPM 和 CocoaPods 使用同一 Git 标签

#### Scenario: 源码包离线切换语言
- **WHEN** 用户解压预演或正式发布生成的 `ALLaunchGuard-<版本>.tar.gz`
- **THEN** 版本根目录同时提供该提交的 `README.md` 与 `README.en.md`，两份文档的语言切换链接均可离线打开，且包内不含私有示例或本地工具目录
