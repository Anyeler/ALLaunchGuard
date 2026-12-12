"""读写作业使用相同的纯数据校验，不接受 diff、命令或任意路径。"""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys


def regression_path(run):
    if not re.fullmatch(r"[1-9][0-9]{0,19}", run):
        raise ValueError("无效的 GitHub 运行 ID")
    return f"Tests/ALLaunchGuardTests/AIRegressionTests{run}.swift"


def validate(root, plan):
    root = root.resolve()
    if set(plan) != {"file", "old", "new", "test"} or not all(
            isinstance(v, str) and v.strip() and len(v.encode()) <= 1800 for v in plan.values()):
        raise ValueError("非法补丁结构或大小")
    file, old, new, test = (plan[k] for k in ("file", "old", "new", "test"))
    test = test.strip()
    if not re.fullmatch(r"Sources/ALLaunchGuard/[A-Za-z][A-Za-z0-9_]*\.swift", file):
        raise ValueError("非法库路径")
    target = regression_path(os.environ.get("GITHUB_RUN_ID", ""))
    for path in (root / file, root / target):
        if path.resolve() != path.absolute():
            raise ValueError("禁止符号链接")
    if (root / target).exists():
        raise ValueError("已有同名回归测试")
    source = (root / file).read_text()
    if old.strip() == new.strip() or source.count(old) != 1 or max(old.count("\n"), new.count("\n")) > 20:
        raise ValueError("需要唯一且有效的小范围替换")
    if re.search(r"(?i)[\x00-\x08\x0b-\x1f;#]|//|/\*|\b(import|Process|FileManager|URLSession|system|exit|popen|exec\w*|dlopen|fatalError|unsafe\w*|setenv|getenv|GITHUB_\w*)\b", new + test):
        raise ValueError("补丁含受限内容")
    if not re.fullmatch(r"XCTAssertEqual\([^{}\n]+\)", test):
        raise ValueError("需要单条回归断言")
    return {file: source.replace(old, new),
            target: ("import XCTest\n@testable import ALLaunchGuard\n\n"
                     f"final class {Path(target).stem}: XCTestCase {{\n"
                     f"    func testRegression() {{\n        {test}\n    }}\n}}\n")}


def load(root, path, digest):
    raw = path.read_bytes()
    if len(raw) > 16000 or hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError("补丁摘要或大小不匹配")
    return validate(root, json.loads(raw))


def reproduce(root, changes):
    target = regression_path(os.environ.get("GITHUB_RUN_ID", ""))
    test = root / target
    with test.open("x") as handle:
        handle.write(changes[target])
    args = ["swift", "test", "--filter", rf"{test.stem}[./]testRegression$"]
    result = subprocess.run(args, cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, timeout=240)
    failure = rf"(?<!\w){re.escape(test.name)}:\d+.*XCTAssertEqual failed"
    if not result.returncode or not re.search(failure, result.stdout):
        raise ValueError("基线未复现断言失败（编译错误不算复现）")
    print("已复现：原始代码回归断言失败", flush=True)
    for file, source in changes.items():
        if file != target:
            (root / file).write_text(source)
    passed = subprocess.check_output(args, cwd=root, text=True, timeout=240)
    if not re.search(r"Executed 1 test, with 0 failures", passed):
        raise ValueError("未实际执行回归测试")
    print("修复后同一断言通过")


if __name__ == "__main__":
    root = Path(sys.argv[1])
    reproduce(root, load(root, Path(sys.argv[2]), sys.argv[3]))
