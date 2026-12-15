---
name: pr-review-loop
description: Get a Stache pull request reviewed and tested by a separate reviewer agent, which also uses the running app, and keep fixing and answering its findings until you both agree. Required before telling the user a PR is ready to merge, and again after any commit that lands after an approval.
---

# Review loop for a Stache pull request

Every PR is validated by a separate `stache-reviewer` agent before it is ready to merge (decision 047). You are the lead: you wrote the change, the reviewer checks it, and you go back and forth until you both agree.

## Before you start

- The branch is pushed and the PR is open. Local tests pass. The CI runner is running (see `CLAUDE.md`).
- The reviewer tests a separate review copy of Stache (`scripts/review/review-app.sh`). It has its own demo data, settings and clipboard, and runs next to the user's Stache without taking the keyboard. Nothing to warn the user about, and there are no permission prompts.

## 1. Start the reviewer

Start it with the Agent tool, `subagent_type: "stache-reviewer"`. Give it only:
- the PR number and the head commit (`gh pr view <PR> --json headRefOid`);
- the PR description's "how to try it" steps.

Don't pass on your own reasoning, worries or a summary of the code. The point is a fresh pair of eyes. Then wait for its report; don't poll.

## 2. Answer every finding

For each numbered finding:
- **You agree:** fix it, run the tests, commit and push. The answer is `fixed in <short sha>: <what changed>`.
- **You disagree:** answer `disagree: <reason>`, with evidence such as a decision, a test or a measurement. Don't skip a finding silently.
- **Nits:** fix them if they're cheap, otherwise say `won't fix: <reason>`.

If a fix changes what the drawer looks like, follow the screenshot rule in `CLAUDE.md`.

## 3. Send your answers to the same reviewer

Use SendMessage to the reviewer's agent ID, so it keeps its context. Send the new head commit and your answer per finding. It re-checks and sends a new report.

## 4. Repeat until you both agree

The loop ends when:
- the reviewer's verdict is `APPROVE` for the current head commit, and
- you have no objection left to anything it said.

Stop and ask the user, giving both positions side by side, when:
- the same finding is still disputed after two rounds,
- five rounds have passed,
- the verdict is `BLOCKED`.

## 5. Record it on the PR

Post one comment with `gh pr comment <PR> --body-file <file>`:

```
**Review loop: approved** (stache-reviewer agent, decision 047)
Commit: <full head sha> · Rounds: <n> · Tests: <result>
Checked in the app: <from the reviewer's last report, with the screens it used>
Needs a check by the user: <from the reviewer's last report, or "nothing">
Findings: <one line each: number, severity, what, and how it was settled>
```

Then make sure the review copy has quit (`scripts/review/review-app.sh stop`). When you tell the user the PR is ready, repeat anything listed under "Needs a check by the user": the user has to try those by hand before merging.

**A commit after the approval voids it.** Send the reviewer the new commits (or start a new one if it's gone) and post a new comment for the new head.
