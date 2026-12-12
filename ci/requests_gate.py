"""仅信任事件元数据和实时 GitHub 权限；不把用户文本插入命令。"""
import json
import os
from pathlib import Path
import subprocess
import sys

REPO = "Anyeler/ALLaunchGuard"


def api(path, data=None):
    args = ["gh", "api", f"repos/{REPO}/{path}"]
    if data is not None:
        args += ["--method", "POST", "--input", "-"]
    return json.loads(subprocess.check_output(args, text=True, timeout=45,
                                              input=None if data is None else json.dumps(data)))


def authorize(event, kind, actor, rerunner, base):
    if event["repository"]["full_name"] != REPO or event["repository"]["private"]:
        raise ValueError("仅公开上游仓库")
    users = {actor, rerunner, event["sender"]["login"]}
    if kind == "workflow_run":
        run = event["workflow_run"]
        users.update([run["actor"]["login"], run["triggering_actor"]["login"]])
        if (run["event"] != "push" or run["conclusion"] != "failure"
                or run["head_branch"] != "main" or run["head_sha"] != base
                or run["head_repository"]["full_name"] != REPO
                or run["path"] != ".github/workflows/ci.yml"):
            raise ValueError("非当前 main 推送 CI 失败")
        latest = api("actions/workflows/ci.yml/runs?branch=main&event=push&per_page=1")["workflow_runs"][0]
        if (latest["id"], latest["run_attempt"], latest["conclusion"]) != (
                run["id"], run["run_attempt"], "failure"):
            raise ValueError("过期的 CI 运行")
        if api(f"commits/{base}")["commit"]["message"].startswith("fix: AI "):
            raise ValueError("跳过机器人提交")
        key = "ci-" + base
    else:
        issue = event["issue"]
        if issue["state"] != "open" or "pull_request" in issue:
            raise ValueError("仅打开的普通 Issue")
        if kind == "issue_comment" and event["action"] == "created":
            users.add(event["comment"]["user"]["login"])
            if event["comment"]["body"].strip() not in ("/ai-fix", "@github-actions[bot] fix"):
                raise ValueError("不是修复指令")
        elif not (kind == "issues" and event["action"] == "labeled" and event["label"]["name"] == "ai-fix"):
            raise ValueError("不是修复标签")
        key = f"issue-{int(issue['number'])}"
    for login in users:
        if login.endswith("[bot]") or api(f"collaborators/{login}/permission")["permission"] not in (
                "admin", "maintain", "write"):
            raise ValueError("触发者或重跑者无写权限")
    if api("git/ref/heads/main")["object"]["sha"] != base:
        raise ValueError("main 已更新")
    if kind != "workflow_run":
        live = api(f"issues/{issue['number']}")
        if (live["state"] != "open" or "pull_request" in live
                or (kind == "issues" and "ai-fix" not in [x["name"] for x in live["labels"]])):
            raise ValueError("Issue 已关闭或标签已移除")
    branch = f"codex/ai-fix-{key}"
    refs = api(f"git/matching-refs/heads/{branch}")
    if (any(item["ref"] == f"refs/heads/{branch}" for item in refs)
            or api(f"pulls?head=Anyeler:{branch}&state=all")):
        raise ValueError("已存在对应分支或 PR")
    return branch


def gate():
    event = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text())
    branch = authorize(event, os.environ["GITHUB_EVENT_NAME"], os.environ["GITHUB_ACTOR"],
                       os.environ["GITHUB_TRIGGERING_ACTOR"], os.environ["GITHUB_SHA"])
    return branch, event


if __name__ == "__main__":
    branch, event = gate()
    if "issue" in event:
        issue = event["issue"]
        context = issue["title"] + "\n" + (issue["body"] or "")
    else:
        log = subprocess.check_output(["gh", "run", "view", str(event["workflow_run"]["id"]),
                                       "--repo", REPO, "--log-failed"], text=True, timeout=60)
        context = "\n".join(line[-450:] for line in log.splitlines()
                            if "error:" in line or "failed:" in line)
    if not context.strip():
        raise ValueError("没有可用的失败诊断")
    Path(sys.argv[1]).write_text(context[:6000])
    print("已授权", branch)
