#!/usr/bin/env bash
# 同一临时包保留旧测试，依次修复两个逻辑错误。
set -euo pipefail
fixture=$(mktemp -d)
mkdir -p "$fixture/Sources/ALLaunchGuard" "$fixture/Tests/ALLaunchGuardTests"
cp Package.swift "$fixture/"
tests="$fixture/Tests/ALLaunchGuardTests"
echo 'import XCTest
final class AIRegressionTests: XCTestCase {
    func testRegression() { XCTAssertEqual(2 + 3, 5) }
}' > "$tests/AIRegressionTests.swift"
echo 'func sumValues(_ a: Int, _ b: Int) -> Int { return a - b }' > "$fixture/Sources/ALLaunchGuard/Math.swift"
echo 'func productOf(_ a: Int, _ b: Int) -> Int { return a + b }' > "$fixture/Sources/ALLaunchGuard/Product.swift"

verify_change() {
  local digest
  digest=$(shasum -a 256 "$fixture/change" | cut -d ' ' -f1)
  python3 -B ci/patch.py "$fixture" "$fixture/change" "$digest"
}

export GITHUB_RUN_ID=1
echo 'Math.swift:1 sumValues(2, 3) returns -1 instead of 5. Fix addition. Regression test: XCTAssertEqual(sumValues(2, 3), 5)' > "$fixture/report"
if [[ ${1:-} == --validator-only ]]; then
  echo '{"file":"Sources/ALLaunchGuard/Math.swift","old":"a - b","new":"a + b","test":"XCTAssertEqual(sumValues(2, 3), 5)"}' > "$fixture/change"
else
  bash ci/model.sh "$fixture/report" "$fixture/change" "$fixture"
fi
verify_change
grep -Eq 'return a *\+ *b' "$fixture/Sources/ALLaunchGuard/Math.swift"
shasum -a 256 "$tests/AIRegressionTests.swift" "$tests/AIRegressionTests1.swift" > "$fixture/previous"

export GITHUB_RUN_ID=12
echo 'Product.swift:1 productOf(2, 3) returns 5 instead of 6. Fix multiplication. Regression test: XCTAssertEqual(productOf(2, 3), 6)' > "$fixture/report"
if [[ ${1:-} == --validator-only ]]; then
  echo '{"file":"Sources/ALLaunchGuard/Product.swift","old":"a + b","new":"a * b","test":"XCTAssertEqual(productOf(2, 3), 6)"}' > "$fixture/change"
else
  dir="$RUNNER_TEMP/inference"
  LD_LIBRARY_PATH="$dir" python3 -B ci/generate.py "$dir" "$fixture/report" "$fixture/change" "$fixture"
fi
verify_change
grep -Eq 'return a *\* *b' "$fixture/Sources/ALLaunchGuard/Product.swift"
shasum -a 256 -c "$fixture/previous"
swift test --package-path "$fixture" | tee "$fixture/result"
grep -Fq 'Executed 3 tests, with 0 failures' "$fixture/result"
