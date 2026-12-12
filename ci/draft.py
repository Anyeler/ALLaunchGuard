"""通过 Git 数据 API 提交受限文件；不执行模型生成的代码。"""
import os
from pathlib import Path
import sys

from patch import load, regression_path
from requests_gate import api, gate, REPO


def draft(branch, base, changes, run):
    target = regression_path(run)
    if target not in changes:
        raise ValueError("回归测试与本次运行不匹配")
    if Path(target).exists() or Path(target).is_symlink():
        raise ValueError("已有同名回归测试")
    parent = api(f"git/commits/{base}")
    title = "fix: AI " + branch.split("/")[-1]
    tree = api("git/trees", dict(base_tree=parent["tree"]["sha"], tree=[
        dict(path=path, mode="100644", type="blob", content=content)
        for path, content in changes.items()]))
    commit = api("git/commits", dict(message=title, tree=tree["sha"], parents=[base]))
    if api("git/ref/heads/main")["object"]["sha"] != base:
        raise ValueError("main 已改变，停止创建分支")
    api("git/refs", dict(ref="refs/heads/" + branch, sha=commit["sha"]))
    link = f"https://github.com/{REPO}/actions/runs/{run}"
    source = ("关联 #" + branch.rsplit("-", 1)[1] if "-issue-" in branch
              else "来源：main CI 失败 " + base)
    body = (f"{source}\n\n基线：{base}；[复现与检查]({link})。\n\n"
            "AI 建议，未经人工确认。请检查回归断言、补齐 OpenSpec 提案与实施授权，"
            "确认测试和评审通过后再考虑合入。")
    pr = api("pulls", dict(base="main", head=branch, title=title, body=body, draft=True))
    print(pr["html_url"])


if __name__ == "__main__":
    branch, _ = gate()
    changes = load(Path("."), Path(sys.argv[1]), os.environ["DIGEST"])
    draft(branch, os.environ["GITHUB_SHA"], changes, os.environ["GITHUB_RUN_ID"])
