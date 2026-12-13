from pathlib import Path
import hashlib
import tarfile
import tempfile
import unittest
from unittest.mock import patch

import release


class ReleaseTests(unittest.TestCase):
    def test_inputs(self):
        good = ["2.1.0", "2.1.0", "refs/heads/main", "a", "a", ["2.0.9"]]
        release.validate(*good)
        for i, value in [(0, "2.1.1"), (2, "refs/heads/other"), (3, "old"),
                         (5, ["2.1.0"]), (5, ["v2.10.0"])]:
            with self.assertRaises(ValueError):
                release.validate(*good[:i], value, *good[i+1:])
        for version in ["v1.0.0", "01.1.1", "2.0", "1.0.0;x"]:
            with self.assertRaises(ValueError):
                release.validate(version, version, *good[2:])

    def test_archive(self):
        with tempfile.TemporaryDirectory() as tmp:
            archive, checksum = release.package("2.1.0", "HEAD", Path(tmp))
            with tarfile.open(archive) as tar:
                paths = {Path(n).parts[1] for n in tar.getnames() if len(Path(n).parts) > 1}
                # 独立于打包清单验证双语入口，避免清单漏项时测试仍通过。
                for name, target in [("README.md", "README.en.md"), ("README.en.md", "README.md")]:
                    with tar.extractfile(f"ALLaunchGuard-2.1.0/{name}") as readme:
                        self.assertIn(f"]({target})", readme.read().decode("utf-8"))
            self.assertEqual(paths, {p.split("/")[0] for p in release.FILES})
            self.assertEqual(checksum.read_text().split()[0], hashlib.sha256(archive.read_bytes()).hexdigest())

    @patch("builtins.print")
    @patch("release.output")
    def test_publish(self, call, _):
        call.return_value = "url"
        release.publish("2.1.0", "sha", "archive", "checksum")
        tag, create = call.call_args_list
        self.assertIn("ref=refs/tags/2.1.0", tag.args)
        self.assertIn("sha=sha", tag.args)
        self.assertEqual(create.args[1:6], ("release", "create", "2.1.0", "archive", "checksum"))
        self.assertIn("--verify-tag", create.args)
        self.assertIn("--generate-notes", create.args)
