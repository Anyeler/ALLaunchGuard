import unittest
from distribution import check, public


class DistributionTests(unittest.TestCase):
    def test_private(self):
        for path in (".codex/config", "Examples/MPLaunchExample/App.swift"):
            with self.assertRaises(ValueError):
                public([path])

    def test_baseline(self):
        pkg = dict(platforms=[dict(platformName="ios", version="15.0")],
                   swiftLanguageVersions=["5"], targets=[dict(path="Sources/ALLaunchGuard")])
        pod = dict(platforms=dict(ios="15.0"), swift_versions=["5.0"], version="1.0.0",
                   source_files="Sources/ALLaunchGuard/**/*.swift",
                   source=dict(git="https://github.com/Anyeler/ALLaunchGuard.git", tag="1.0.0"))
        project = "IPHONEOS_DEPLOYMENT_TARGET = 15.0; SWIFT_VERSION = 5.0;"
        check(pkg, pod, project)
        with self.assertRaises(ValueError):
            check(pkg, pod, project + "IPHONEOS_DEPLOYMENT_TARGET = 14.0;")
        with self.assertRaises(ValueError):
            check(pkg, dict(pod, swift_versions=["6"]), project)
