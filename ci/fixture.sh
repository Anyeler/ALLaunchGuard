#!/usr/bin/env bash
# 复用包清单，在独立目录复现一个真实 Swift 逻辑错误，不修改产品源码。
set -euo pipefail
fixture=$(mktemp -d)
mkdir -p "$fixture/Sources/ALLaunchGuard" "$fixture/Tests/ALLaunchGuardTests"
cp Package.swift "$fixture/"
echo 'func sumValues(_ a: Int, _ b: Int) -> Int { return a - b }' > "$fixture/Sources/ALLaunchGuard/Math.swift"
echo 'Math.swift:1 sumValues(2, 3) returns -1 instead of 5. Fix addition. Regression test: XCTAssertEqual(sumValues(2, 3), 5)' > "$fixture/report"
if [[ ${1:-} == --validator-only ]]; then
  echo '{"file":"Sources/ALLaunchGuard/Math.swift","old":"a - b","new":"a + b","test":"XCTAssertEqual(sumValues(2, 3), 5)"}' > "$fixture/change"
else
  bash ci/model.sh "$fixture/report" "$fixture/change" "$fixture"
fi
digest=$(shasum -a 256 "$fixture/change" | cut -d ' ' -f1)
python3 -B ci/patch.py "$fixture" "$fixture/change" "$digest"
grep -Eq 'return a *\+ *b' "$fixture/Sources/ALLaunchGuard/Math.swift"
