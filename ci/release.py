"""仅对 main 已验证提交生成源码包。只有独立的发布作业能写 GitHub。"""
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
import tarfile

from distribution import output, public

REPO = "Anyeler/ALLaunchGuard"
VERSION = r"(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)"
FILES = ["Package.swift", "ALLaunchGuard.podspec", "README.md", "README.en.md", "LICENSE",
         "Sources/ALLaunchGuard", "Tests/ALLaunchGuardTests"]


def validate(version, declared, ref, sha, main, existing):
    if ref != "refs/heads/main" or sha != main:
        raise ValueError("仅允许当前 main 的提交")
    if not re.fullmatch(VERSION, version, re.ASCII) or version != declared:
        raise ValueError("请输入与 podspec 一致的 X.Y.Z")
    for tag in existing:
        match = re.fullmatch("v?" + VERSION, tag, re.ASCII)
        if match and tuple(map(int, match.groups())) >= tuple(map(int, version.split("."))):
            raise ValueError(f"已有相同或更高版本: {tag}")


def preflight(version, sha, ref):
    if output("git", "rev-parse", "HEAD") != sha:
        raise ValueError("检出提交不匹配")
    spec = output("git", "show", f"{sha}:ALLaunchGuard.podspec")
    declared, = re.findall(r"^\s*s\.version\s*=\s*'([^']+)'", spec, re.M)
    existing = []
    for path, field in [("tags", "name"), ("releases", "tag_name")]:
        existing.extend(output("gh", "api", "--paginate", f"repos/{REPO}/{path}",
                               "--jq", ".[]." + field).splitlines())
    main = output("gh", "api", f"repos/{REPO}/git/ref/heads/main", "--jq", ".object.sha")
    validate(version, declared, ref, sha, main, existing)


def package(version, sha, folder):
    folder.mkdir(parents=True, exist_ok=True)
    prefix = f"ALLaunchGuard-{version}"
    archive = folder / f"{prefix}.tar.gz"
    subprocess.run(["git", "archive", "--format=tar.gz", f"--prefix={prefix}/",
                    "-o", str(archive), sha, "--", *FILES], check=True)
    with tarfile.open(archive) as tar:
        public(tar.getnames())
        for entry in tar:
            if not entry.isdir() and not entry.isfile():
                raise ValueError(entry.name)
        for name in FILES:
            tar.getmember(f"{prefix}/{name}")
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    checksum = folder / "SHA256SUMS"
    checksum.write_text(f"{digest}  {archive.name}\n")
    print(checksum.read_text())
    return archive, checksum


def publish(version, sha, archive, checksum):
    output("gh", "api", "--method", "POST", f"repos/{REPO}/git/refs",
           "-f", f"ref=refs/tags/{version}", "-f", f"sha={sha}")
    print(f"已创建标签 {version}；后续失败请核对 Release 和附件，不要移动标签", flush=True)
    print(output("gh", "release", "create", version, str(archive), str(checksum),
                 "--repo", REPO, "--verify-tag", "--generate-notes", "--title", version))


if __name__ == "__main__":
    version, dest = sys.argv[1:]
    sha = os.environ.get("GITHUB_SHA") or output("git", "rev-parse", "HEAD")
    ref = os.environ.get("GITHUB_REF") or output("git", "symbolic-ref", "HEAD")
    preflight(version, sha, ref)
    files = package(version, sha, Path(dest))
    if os.getenv("CONFIRM_RELEASE") == "true":
        if (os.getenv("GITHUB_EVENT_NAME") != "workflow_dispatch"
                or os.getenv("GITHUB_REPOSITORY") != REPO):
            raise ValueError("仅允许仓库手动发布")
        preflight(version, sha, ref)
        publish(version, sha, *files)
    else:
        print(f"预演成功：{version} @ {sha}，未发布")
