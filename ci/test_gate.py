import unittest
from unittest.mock import patch
import requests_gate as gate


class GateTests(unittest.TestCase):
    def setUp(self):
        self.user = {"login": "owner"}
        self.event = dict(repository=dict(full_name=gate.REPO, private=False), sender=self.user,
                          issue=dict(number=2, state="open"), action="created",
                          comment=dict(body="/ai-fix", user=self.user))
        self.responses = {
            "collaborators/owner/permission": dict(permission="write"),
            "collaborators/visitor/permission": dict(permission="read"),
            "git/ref/heads/main": dict(object=dict(sha="sha")),
            "issues/2": dict(state="open", labels=[dict(name="ai-fix")]),
            "commits/sha": dict(commit=dict(message="feat: change")),
            "actions/workflows/ci.yml/runs?branch=main&event=push&per_page=1":
                dict(workflow_runs=[dict(id=7, run_attempt=1, conclusion="failure")]),
        }
        mock = patch("requests_gate.api", side_effect=lambda key: self.responses.get(key, []))
        mock.start()
        self.addCleanup(mock.stop)

    def auth(self, kind="issue_comment", user="owner"):
        return gate.authorize(self.event, kind, "owner", user, "sha")

    def test_issue(self):
        self.assertEqual(self.auth(), "codex/ai-fix-issue-2")
        self.event["comment"]["body"] = "@github-actions[bot] fix"
        self.auth()
        for login in ["visitor", "github-actions[bot]"]:
            with self.assertRaises(ValueError):
                self.auth(user=login)
        self.event["comment"]["body"] = "/ai-fix extra"
        with self.assertRaises(ValueError):
            self.auth()
        self.event.update(action="labeled", label=dict(name="ai-fix"))
        self.auth("issues")
        self.event["issue"]["pull_request"] = {}
        with self.assertRaises(ValueError):
            self.auth("issues")

    def test_duplicate(self):
        self.responses["pulls?head=Anyeler:codex/ai-fix-issue-2&state=all"] = [{}]
        with self.assertRaises(ValueError):
            self.auth()

    def test_exact_branch(self):
        self.event["issue"]["number"] = 1
        self.responses["issues/1"] = self.responses["issues/2"]
        branch = "codex/ai-fix-issue-1"
        refs = [{"ref": f"refs/heads/{branch}2"}]
        self.responses[f"git/matching-refs/heads/{branch}"] = refs
        self.assertEqual(self.auth(), branch)
        refs.append({"ref": f"refs/heads/{branch}"})
        with self.assertRaisesRegex(ValueError, "已存在"):
            self.auth()

    def test_ci(self):
        run = dict(event="push", path=".github/workflows/ci.yml", id=7, run_attempt=1,
                   conclusion="failure", head_sha="sha", head_branch="main",
                   head_repository=self.event["repository"], actor=self.user, triggering_actor=self.user)
        self.event["workflow_run"] = run
        self.assertEqual(self.auth("workflow_run"), "codex/ai-fix-ci-sha")
        self.responses["git/matching-refs/heads/codex/ai-fix-ci-sha"] = [
            {"ref": "refs/heads/codex/ai-fix-ci-sha"}]
        with self.assertRaisesRegex(ValueError, "已存在"):
            self.auth("workflow_run")
        del self.responses["git/matching-refs/heads/codex/ai-fix-ci-sha"]
        for key, value in [("head_sha", "old"), ("event", "pull_request"), ("run_attempt", 2),
                           ("actor", dict(login="renovate[bot]"))]:
            self.event["workflow_run"] = dict(run, **{key: value})
            with self.assertRaises(ValueError):
                self.auth("workflow_run")
