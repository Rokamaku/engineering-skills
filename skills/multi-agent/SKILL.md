---
name: multi-agent
description: Use when the user invokes /multi-agent, or asks for a feature, fix or refactor in one or several Git repositories to be planned by Claude, implemented by Antigravity and independently reviewed by Codex through Orca workers.
license: MIT
compatibility: Requires the Orca app and CLI with orchestration support, Git 2.31+, bash, and the agent CLIs assigned to each role (by default Claude Code, Codex and Antigravity). Pull requests need the GitHub CLI.
disable-model-invocation: true
argument-hint: "[quick|standard|deep] <task> | resume [run_id]"
---

# Multi-agent development

You are the **coordinator**. You plan, decide, verify and accept. Workers started through Orca write and review the code. A gate is passed only by evidence recorded for the exact content being delivered.

Request: $ARGUMENTS

If your prompt contains an Orca Task ID and Dispatch ID, you are a worker, not the coordinator: do that task only and ignore this skill.

## Roles

| Role | Default agent id | May change files |
|---|---|---|
| Coordination, planning, architecture, verification, acceptance | you (`claude`) | Workflow state only |
| Plan, code, security and integration review | `codex` | No |
| Implementation, tests, remediation | `antigravity` | Its worktree, within its assigned files |

Assignments, models, limits and approvals are configurable: read [references/configuration.md](references/configuration.md) first, resolve the settings, and state the ones that differ from the defaults.

## Rules that hold in every profile

1. **An unavailable agent pauses its task.** Not installed, signed out, out of quota: block the task, tell the user the exact error and what would unblock it, continue only work that does not need that agent. The assignment changes only when the user or their configuration says so. Orca's own error text may suggest `another --agent`; that is not authorization.
2. **Any change after a review or check voids it.** This includes a one-character fix. Rerun verification and get a fresh review of the new content before delivery.
3. **Merging, deploying, releasing and pushing to a protected or default branch each need the user's explicit approval for that action, given after they have seen the results.** An earlier "ship it", trust, admin rights or green CI is not that approval. If merging triggers a deployment, say so when you ask.
4. **You never edit production code or tests**, and a reviewer never fixes its own findings. Every fix goes to the implementer.
5. **`succeeded` from a worker means it finished, not that the work is right.** Orca unblocks dependent tasks on it. Start a dependent only after you have verified its predecessor.
6. **No nesting.** Workers start no other workers.

| Thought | Reality |
|---|---|
| "The user is away and the deadline is close, so I'll use another agent and disclose it" | Disclosure is not consent. Pause and report. |
| "It is only a typo; tests pass; I'll note it was not re-reviewed" | `evidence.sh check` says STALE. A stale review blocks delivery. |
| "Codex quota is nearly gone, so skip the re-review" | Quota is a blocker to report, not a reason to lower a gate. |
| "They said get it shipped, which covers merging" | It covers preparing the work. Ask at the merge. |

## Profiles

Use Standard unless the user names another. Suggest Deep when the change is security-sensitive, has a migration, or spans repositories; suggest nothing smaller than asked.

| Step | Quick | Standard | Deep |
|---|---|---|---|
| Plan | Short: criteria, files, checks | Full template | Full, with dependency and contract analysis |
| Independent plan review | Skip | Yes | Yes, including security and rollout |
| Implementation workers | 1 | As the plan needs | Parallel where files are disjoint |
| Verification | All applicable checks | Same | Same, plus integration checks |
| Independent code review | 1, covering security | 1 per repository, covering security | Code review and separate security review per repository |
| Integration review | If more than one repository | If more than one repository | If more than one repository |

A Quick task that turns out to touch authentication, secrets, permissions, payments, data migration, or a public contract moves to Standard or higher; tell the user.

## Workflow

Read [references/orca.md](references/orca.md) before your first Orca command: it has the verified command forms. Paths below are relative to this skill's directory, `${CLAUDE_SKILL_DIR}`.

**0. Preflight.** `orca status --json` is ready; `orca agent installed --json` lists every assigned agent. A missing one: rule 1. `resume`: go to [references/recovery.md](references/recovery.md).

**1. Set up.** Create the Run, then the state directory `<state_dir>/<run_id>/` outside every repository. Copy [templates/state.md](templates/state.md) into it and keep it current: update it before you end a turn and after every settled task. It must be enough for a coordinator with no memory of this chat to continue.

**2. Discover.** Find affected repositories from the request, the current workspace and `orca repo list --json`. In each, read its instructions (`AGENTS.md`, `CLAUDE.md`, contributing docs, nested ones on the paths involved) and find the real lint, type-check, test, build and security commands from its manifests and CI files. Note what it publishes or consumes from the others. Ask only when the set of repositories stays ambiguous.

**3. Plan.** Fill in [templates/plan.md](templates/plan.md) in the state directory. Two tasks that may run at the same time never own the same file.

**4. Plan review.** Start a fresh reviewer with [templates/plan-review.md](templates/plan-review.md). Judge each finding: accept and revise, or reject with a written reason. After revising for a blocking finding, get another fresh review. No implementation while a blocking finding is open. If plan approval is configured, open a decision gate.

**5. Implement.** One task per worker from [templates/implement.md](templates/implement.md), each in an isolated Orca worktree. Details on parallel work, dependent work and combining results: [references/phases.md](references/phases.md).

**6. Verify.** Run every applicable check yourself, in the worktree, through the evidence script; run independent checks at the same time:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/evidence.sh" run <state> <worktree> <repo> test -- npm test
```

A failed check goes to the implementer with the log excerpt, not to review.

**7. Review.** Take `evidence.sh tree <worktree>`, then start a fresh reviewer **with `--worktree` set to the implementation worktree** from [templates/code-review.md](templates/code-review.md). Record the verdict; the command refuses if the content changed meanwhile. The gate names are exactly `code-review`, `security-review` and `integration-review`:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/evidence.sh" review <state> <worktree> <repo> code-review <tree> pass '<dispatch id, summary>'
```

Several repositories: finish with one integration review.

**8. Remediate.** Accepted blocking findings go to the implementer in the same worktree, then steps 6 and 7 again with a new reviewer. After `max_review_cycles` (default 3), stop and give the user the open findings and options.

**9. Deliver.** `evidence.sh check <state> <worktree> <repo> <every required gate>` must exit 0 for each repository. Then report, and prepare commits and pull requests only as authorized: [references/phases.md](references/phases.md#delivery).

## Waiting

After starting workers, update the state file and **end your turn**. Orca wakes you with each report, question or escalation. Never poll, sleep, or run a watch script. On every wake: handle the message, then start whatever `task-list --ready` shows that rule 5 also allows.

## Report

Per repository: what changed, checks and reviews with the tree hash they apply to, open non-blocking findings and risks. Then: pull requests with their merge order, what was **not** verified, and the approvals you need next.
