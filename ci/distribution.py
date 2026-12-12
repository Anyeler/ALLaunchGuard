"""检查两个分发渠道、示例与公开文件边界。"""
import json
from pathlib import Path
import re
import subprocess


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def public(paths):
    for path in paths:
        if any(p.lower() in (".codex", "mplaunchexample") for p in Path(path).parts):
            raise ValueError(f"私有路径: {path}")


def check(package, pod, project):
    if (not any(p["platformName"] == "ios" and p["version"] == "15.0"
                for p in package["platforms"])
            or package["swiftLanguageVersions"] != ["5"]
            or package["targets"][0]["path"] != "Sources/ALLaunchGuard"
            or pod["platforms"]["ios"] != "15.0" or pod["swift_versions"] != ["5.0"]
            or pod["source_files"] != "Sources/ALLaunchGuard/**/*.swift"
            or pod["source"] != {"git": "https://github.com/Anyeler/ALLaunchGuard.git",
                                 "tag": pod["version"]}):
        raise ValueError("SwiftPM / CocoaPods 分发配置不一致")
    for key, value in [("IPHONEOS_DEPLOYMENT_TARGET", "15.0"), ("SWIFT_VERSION", "5.0")]:
        if set(re.findall(rf"\b{key}\s*=\s*([^;]+);", project)) != {value}:
            raise ValueError(key)


if __name__ == "__main__":
    public(output("git", "ls-files", "-z").split("\0"))
    check(json.loads(output("swift", "package", "dump-package")),
          json.loads(output("pod", "ipc", "spec", "ALLaunchGuard.podspec")),
          Path("Examples/BasicExample/BasicExample.xcodeproj/project.pbxproj").read_text())
    print("SwiftPM / CocoaPods / BasicExample: iOS 15.0, Swift 5")
