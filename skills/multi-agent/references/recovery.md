# Blockers, failures and resuming

## Resume after compaction, a restart or in a new session

1. Find the Run: `orca orchestration run-current --json`. If it is null, use the id the user gave, or match `orca orchestration run-list --json` with the directories in `state_dir`. Several candidates: ask.
2. Read `<state_dir>/<run_id>/state.md` and the plan.
3. In a different session from the one that started the Run, bind it with `orca orchestration run-use --id <run_id> --json`. If `previousCoordinator` is `live`, another chat is coordinating: ask the user before continuing.
4. Compare the state file with Orca, which is the authority on workers: `task-list`, `worker-list --run <run_id> --json`, `gate-list`, and `inbox --terminal run:<run_id> --limit 50 --full` for reports that arrived while you were away.
5. Compare it with Git, which is the authority on content: `evidence.sh check` for each repository. Trust its output, not remembered results.
6. Continue from the first unfinished step. Never restart a task that Orca shows as running or completed.

## An agent is unavailable

| Sign | Meaning |
|---|---|
| Missing from `orca agent installed`, or `reason: not_installed` with `effectsApplied: false` | Not installed; nothing was started |
| `worker-start` fails with `failedStage: agent_readiness` | Often a sign-in or first-run prompt; look with `worker-show` and `worker-read` |
| Escalation, or output naming a usage limit, quota, rate limit, 401, 403 or login | Out of quota or signed out |
| `worker-show` has `observation.agentWait` | Waiting for a permission only the user can give; the worker is healthy |

Then:

1. Create a gate on the affected task: `gate-create --task <task_id> --question 'Codex is out of quota until 18:00. Wait, or assign another agent?' --options '["wait","reassign"]'`. If the task already has a failed attempt, record the blocker in the state file instead.
2. Tell the user the agent, the exact error, the affected tasks, what still continues, and how to unblock (install, sign in, wait for the reset, or name another agent).
3. Continue tasks that do not depend on it. When nothing is left, end your turn.
4. Reassign only on the user's word or a configured `provider_fallback`. Note it in the state file and the final report.

A half-finished implementation stays in its worktree. When the agent is back, continue it there.

## A worker failed or went quiet

- `worker_done` with `outcome: failed`: read why. Fix the cause (task wording, missing access, wrong plan), then retry the same task: `worker-start --task <task_id> --retry-of <dispatch_id> --agent <agent>` reuses its worktree.
- `escalation` with `stopReason: exited`: the process ended. Retry as above.
- `stopReason: lost`, or liveness `unverifiable`: the worker may still be running. Inspect `worker-show`; do not start a second one in the same worktree. Report the uncertainty if it stays.
- `closedBy: user`: do not restart unless the user asks.
- Silence is not failure. Do not stop a worker because it is slow.
- The same start against an unchanged cause fails the same way. After three failed starts Orca breaks the circuit and fails the task: report it. Never get around that with a new task or Run.

For anything else read `orca skills get orchestration --reference recovery-and-cleanup`.

## Loops

Count plan reviews and remediation cycles in the state file before starting each one; a resumed session continues the count. If the same finding returns twice, the task or the plan is wrong: revise the plan or ask the user rather than sending it a third time.
