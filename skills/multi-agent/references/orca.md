# Orca commands for this workflow

Verified against Orca 1.4.323. The installed guide wins if it differs: `orca skills get orchestration` (add `--reference <name>` for one topic). Check a flag with `orca orchestration <command> --help` before using one that is not listed here.

`orca` below means the value of `ORCA_CLI_COMMAND` when that is set. Type it out each time: zsh does not split a variable such as `O="orca orchestration"` into words. `--environment local` pins a command to this machine.

## Preflight and discovery

```bash
orca status --json                                  # result.runtime.state must be "ready"
orca agent installed --json                         # ids accepted by --agent
orca agent models --agent <agent> --json            # only when a model is configured
orca repo list --json                               # repo ids, paths, remotes
orca worktree current --json                        # the workspace you are in
```

A project can be one Git repository or a folder holding several. From a folder workspace, `new-child` needs `--repo id:<repoId>`. A repository that is not registered must be added with `orca repo add --path <absolute path> --json`; ask the user first, because it appears in their sidebar.

If the repositories live on another machine, read `orca skills get orchestration --reference placement-and-remote` and follow "Which machine".

## Run, tasks and dependencies

```bash
orca orchestration run-create --environment local --objective '<goal>' --json
orca orchestration task-create --environment local --spec-file <file> --task-title '<title>' --deps '["task_…"]' --json
orca orchestration task-list --environment local --ready --json
```

Write specs to files in the state directory and pass `--spec-file`; never use heredocs for them. `--deps` unblocks a task when its predecessor reports `succeeded`, whatever the report says.

## Start workers

```bash
# Implementation: new isolated worktree
orca orchestration worker-start --environment local --task <task_id> --worktree new-child --repo id:<repoId> --name <short-name> --agent <implementer> --full --json

# Review, or more work in an existing worktree
orca orchestration worker-start --environment local --task <task_id> --worktree 'id:<repoId>::<absolute path>' --agent <reviewer> --full --json
```

- A new worktree starts from the repository's **default branch**, never from yours. Pass `--base-branch <ref>` when the user's work is elsewhere. Record the receipt's `baseRef`, and the worktree id from `effects[]` where `kind` is `worktree`.
- Confirm the base commit with `git -C <worktree> rev-parse HEAD` before the worker changes anything, and record it as `BASE`.
- `--worktree current` is **your** checkout. It is never right for a reviewer.
- `--model <id>` only when configured; `--effort` needs `--model`.
- Setup hooks follow the project's policy. Ask before `--setup run` on a repository whose `orca.yaml` the user has not approved.
- Exit 0 with `state: ready` means the worker has the task. On failure follow the receipt; never rerun blindly.

Start independent workers together from one shell command, up to `max_parallel_workers`:

```bash
d=$(mktemp -d)
orca orchestration worker-start … --task <t1> … --json >"$d/1.out" 2>"$d/1.err" & p1=$!
orca orchestration worker-start … --task <t2> … --json >"$d/2.out" 2>"$d/2.err" & p2=$!
s=0; wait "$p1" || s=$?; echo "1 exit $s"
s=0; wait "$p2" || s=$?; echo "2 exit $s"
for f in "$d"/*; do echo "== $f"; cat "$f"; done
```

Read every receipt. A missing one is an unknown outcome: check `worker-list` before anything else.

## Messages

| Need | Command |
|---|---|
| Answer a worker's question | `orca orchestration reply --id <message_id> --body '<answer>'` |
| Steer or continue a worker | `orca orchestration send --to dispatch:<dispatch_id> --subject '<title>' --body-file <file>` |
| Read its recent output | `orca orchestration worker-read --dispatch <dispatch_id>` |
| Its state and liveness | `orca orchestration worker-show --dispatch <dispatch_id> --json` |
| Mail already handled | `orca orchestration inbox --terminal run:<run_id> --limit 50 --full` |
| Unanswered worker questions | `orca orchestration inbox --run <run_id> --pending-questions` |

Reports arrive as messages: `worker_done` (with `outcome`), `question`, `escalation`. Sending to a finished implementer reopens it with its context, which suits remediation. A reviewer is always a new `worker-start`, never a follow-up.

## Decision gates

```bash
orca orchestration gate-create --task <task_id> --question '<question>' --options '["approve","reject"]' --json
orca orchestration gate-resolve --id <gate_id> --resolution '<the user's answer>' --json
orca orchestration gate-list --run <run_id> --json
```

A pending gate sets its task to `blocked`, and `worker-start` refuses it with `task_not_startable`. Resolving returns the task to `ready`. Use gates for plan approval, scope expansion, blocked providers, and delivery approvals. Create the task the gate protects first, ask the user in chat, and resolve the gate only with an answer the user gave.

## Finish

Settled workers close by themselves. A worker that got its own new worktree may be kept open (`keepOpenByDefault` in its receipt): run `orca orchestration worker-release --dispatch <dispatch_id>` once no more remediation is coming. Never use `orca orchestration reset`.
