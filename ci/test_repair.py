import os
import subprocess
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import draft
import generate
from patch import load, reproduce, validate


class RepairTests(unittest.TestCase):
    def setUp(self):
        env = patch.dict(os.environ, GITHUB_RUN_ID="1")
        env.start()
        self.addCleanup(env.stop)
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.plan = dict(file="Sources/ALLaunchGuard/Math.swift", old="a - b",
                         new="a + b", test="XCTAssertEqual(add(1, 2), 3)")
        self.src = self.root / self.plan["file"]
        self.src.parent.mkdir(parents=True)
        self.src.write_text("return a - b")
        self.tests = self.root / "Tests/ALLaunchGuardTests"
        self.tests.mkdir(parents=True)

    def test_separate_regressions(self):
        old = self.tests / "AIRegressionTests.swift"
        old.write_text("legacy")
        first = validate(self.root, self.plan)
        path = "Tests/ALLaunchGuardTests/AIRegressionTests1.swift"
        self.assertIn("class AIRegressionTests1:", first[path])
        (self.root / path).write_text(first[path])
        with self.assertRaisesRegex(ValueError, "同名"):
            validate(self.root, self.plan)
        os.environ["GITHUB_RUN_ID"] = "12"
        second = validate(self.root, self.plan)
        self.assertIn("class AIRegressionTests12:", second["Tests/ALLaunchGuardTests/AIRegressionTests12.swift"])
        self.assertEqual((self.root / path).read_text(), first[path])
        self.assertEqual(old.read_text(), "legacy")

    def test_run_boundary(self):
        for value in ("", "0", "012", "-1", "１", "../1", "2\n", "x", "1" * 21):
            os.environ["GITHUB_RUN_ID"] = value
            with self.subTest(value=value), self.assertRaises(ValueError):
                validate(self.root, self.plan)
        os.environ["GITHUB_RUN_ID"] = "23"
        (self.tests / "AIRegressionTests23.swift").symlink_to(self.src)
        with self.assertRaisesRegex(ValueError, "符号链接"):
            validate(self.root, self.plan)

    @patch("patch.subprocess.run")
    def test_other_failure_does_not_count(self, run):
        run.return_value = subprocess.CompletedProcess([], 1, "AIRegressionTests12.swift:6: XCTAssertEqual failed")
        with self.assertRaisesRegex(ValueError, "未复现"):
            reproduce(self.root, validate(self.root, self.plan))
        self.assertEqual(self.src.read_text(), "return a - b")

    def test_reject(self):
        valid = validate(self.root, self.plan)
        self.assertEqual(valid, validate(self.root, dict(self.plan, test=" " + self.plan["test"])))
        for k, v in [("file", "../bad.swift"), ("file", ".github/workflows/ci.yml"),
                     ("file", "Tests/ALLaunchGuardTests/Example.swift"), ("new", "a - b"),
                     ("new", "exit(0)"), ("test", "XCTAssertEqual(1, 2); fatalError()"),
                     ("new", "x"*2000), ("old", "not found")]:
            with self.assertRaises(ValueError):
                validate(self.root, dict(self.plan, **{k: v}))
        with self.assertRaises(ValueError):
            load(self.root, self.src, "bad")
        self.src.with_name("Link.swift").symlink_to(self.src)
        with self.assertRaises(ValueError):
            validate(self.root, dict(self.plan, file="Sources/ALLaunchGuard/Link.swift"))

    @patch("generate.subprocess.check_output", side_effect=subprocess.TimeoutExpired("llama", 300))
    def test_timeout(self, call):
        with self.assertRaises(subprocess.TimeoutExpired):
            generate.infer(self.root, "bug", "return a - b")
        self.assertEqual(call.call_args.kwargs["timeout"], 300)

    @patch("draft.api")
    def test_draft(self, api):
        changes = validate(self.root, self.plan)
        with self.assertRaisesRegex(ValueError, "不匹配"):
            draft.draft("codex/ai-fix-issue-2", "base", changes, "12")
        api.assert_not_called()
        api.side_effect = [{"tree": {"sha": "tree"}}, {"sha": "tree2"}, {"sha": "new"},
                           {"object": {"sha": "base"}}, {}, {"html_url": "draft"}]
        draft.draft("codex/ai-fix-issue-2", "base", changes, "1")
        calls = [c.args for c in api.call_args_list]
        self.assertEqual([c[0] for c in calls], ["git/commits/base", "git/trees", "git/commits",
                                                "git/ref/heads/main", "git/refs", "pulls"])
        self.assertEqual(calls[2][1]["parents"], ["base"])
        files = {item["path"]: item["content"] for item in calls[1][1]["tree"]}
        self.assertEqual(files, changes)
        self.assertIn("Tests/ALLaunchGuardTests/AIRegressionTests1.swift", files)
        self.assertEqual(calls[-1][1]["base"], "main")
        self.assertTrue(calls[-1][1]["draft"])
        api.side_effect = [{"tree": {"sha": "tree"}}, {"sha": "tree2"}, {"sha": "new"},
                           {"object": {"sha": "advanced"}}]
        with self.assertRaises(ValueError):
            draft.draft("codex/ai-fix-issue-2", "base", changes, "1")
        self.assertEqual(api.call_args.args[0], "git/ref/heads/main")
