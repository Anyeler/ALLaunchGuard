import subprocess
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import draft
import generate
from patch import load, validate


class RepairTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.plan = dict(file="Sources/ALLaunchGuard/Math.swift", old="a - b",
                         new="a + b", test="XCTAssertEqual(add(1, 2), 3)")
        self.src = self.root / self.plan["file"]
        self.src.parent.mkdir(parents=True)
        self.src.write_text("return a - b")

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
        api.side_effect = [{"tree": {"sha": "tree"}}, {"sha": "tree2"}, {"sha": "new"},
                           {"object": {"sha": "base"}}, {}, {"html_url": "draft"}]
        draft.draft("codex/ai-fix-issue-2", "base", changes, 1)
        calls = [c.args for c in api.call_args_list]
        self.assertEqual([c[0] for c in calls], ["git/commits/base", "git/trees", "git/commits",
                                                "git/ref/heads/main", "git/refs", "pulls"])
        self.assertEqual(calls[2][1]["parents"], ["base"])
        self.assertEqual(calls[-1][1]["base"], "main")
        self.assertTrue(calls[-1][1]["draft"])
        api.side_effect = [{"tree": {"sha": "tree"}}, {"sha": "tree2"}, {"sha": "new"},
                           {"object": {"sha": "advanced"}}]
        with self.assertRaises(ValueError):
            draft.draft("codex/ai-fix-issue-2", "base", changes, 1)
        self.assertEqual(api.call_args.args[0], "git/ref/heads/main")
