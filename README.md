# engineering-skills

Agent Skills for software engineering. Currently one:

## multi-agent

`/multi-agent` runs a development workflow across one or several Git repositories with separated roles, using [Orca](https://orca.dev) to run the workers:

| | Agent | Does |
|---|---|---|
| Coordinator | Claude Code | Plans, decides, verifies, accepts. Never writes production code |
| Reviewer | Codex CLI | Reviews plans, code, security and integration. Never fixes |
| Implementer | Antigravity CLI | Writes code and tests, fixes findings |
| Infrastructure | Orca | Workers, task graph, worktrees, messages, decision gates |

The skill is instructions, templates, and one small bash script. There is no daemon, no extra framework, and nothing to configure before the first use.

### Requirements

- Orca with its CLI on `PATH`, running, and the repositories added as projects
- Claude Code, Codex CLI and Antigravity CLI, each installed and signed in. `orca agent installed` must list `claude`, `codex` and `antigravity`
- Git 2.31 or later, and bash
- GitHub CLI, only for pull requests

### Install

From GitHub, as a global Claude Code skill:

```bash
npx skills add Rokamaku/engineering-skills --skill multi-agent --agent claude-code --global
```

Leave out `--global` to install into the current project. From a local clone, replace `Rokamaku/engineering-skills` with its path. Without `npx`, copy or link `skills/multi-agent` to `~/.claude/skills/multi-agent`. Start a new Claude Code session afterwards.

Update with `npx skills update multi-agent --global`; remove with `npx skills remove multi-agent --global`.

### Use

Start Claude Code **inside Orca**, in a workspace of one of the repositories, and type:

```text
/multi-agent Add rate limiting to the public API
/multi-agent quick Fix the off-by-one in the pagination footer
/multi-agent deep Move session tokens from the web app to the auth service
/multi-agent resume
```

The skill runs only when you invoke it. You can change settings in the same sentence: "use at most two workers", "stop for my approval after the plan", "you may open draft pull requests".

| Profile | For | Adds |
|---|---|---|
| `quick` | Small, local fixes | Short plan, one implementer, one code review |
| `standard` (default) | Most work | Full plan, independent plan review, code review per repository |
| `deep` | Architecture, security, several repositories | Dependency analysis, separate security review, parallel work |

Every profile runs all applicable checks and an independent review. Work spanning repositories always gets an integration review.

It stops for you when an agent is unavailable, when three review cycles did not converge, before going outside the agreed scope, and before committing, opening pull requests, merging or deploying. Merging and deploying always need a separate yes, given after you have seen the results.

### Configure

Optional. Global settings go in `~/.config/multi-agent/config.yaml`, repository settings in `.multi-agent.yaml` at the repository root. All keys and defaults: [configuration.md](skills/multi-agent/references/configuration.md).

```yaml
# ~/.config/multi-agent/config.yaml
agents:
  code_review: { agent: codex, model: <id from "orca agent models">, effort: high }
limits:
  max_parallel_workers: 2
approvals:
  plan: true
```

```yaml
# .multi-agent.yaml
profile: deep
commands:
  test: make test-unit
```

A repository file can make the workflow stricter but not looser: it cannot change agents, enable fallback, or remove approvals unless you confirm.

### How it works

```text
you ─ /multi-agent ─► Claude: discover ► plan ─► Codex: plan review ─┐
                        ▲                                  reject ◄──┤
                        │                                            ▼ approve
                        │        Antigravity: implement, one Orca worktree per parallel task
                        │                                            ▼
                        │        Claude: run the repository's checks, record evidence
                        │                                            ▼
                        ├─ blocking findings ◄─── Codex: fresh review in that worktree
                        │                                            ▼ approve
                        └─ deliver: report ► commit ► PR, as authorized. Merge only on a separate yes
```

- **Evidence is tied to content.** `scripts/evidence.sh` fingerprints a worktree as a Git tree hash, including untracked files, and records every check and review against it. Any later edit makes the record stale and blocks delivery. Committing the same content does not.
- **Orca holds the workflow state:** Run, tasks, dependencies, gates, messages. Plans, evidence and a resume file live in `~/.local/state/multi-agent/<run_id>/`, outside your repositories.
- **Dependencies are not quality gates.** Orca unblocks a task when its predecessor finishes, so the coordinator verifies the predecessor before starting it.

### Example: two repositories

`/multi-agent Return the user's locale from the API and render it in the web app`

1. Claude reads both repositories' instructions and CI, and plans: T1 API contract, T2 unrelated API cleanup in parallel, T3 web rendering after T1.
2. Codex rejects the plan because the old web app breaks during rollout. Claude makes the field optional; a new Codex worker approves.
3. Antigravity does T1 and T2 at the same time in separate worktrees. Claude verifies both, combines them, then starts T3.
4. Codex reviews each repository and then the integration. One finding goes back to Antigravity, and only the affected gates run again.
5. Claude reports. After your approval it commits and opens two linked pull requests: API first, then web as a draft.

### Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `Antigravity isn't installed on this computer` | Install it, sign in, check `orca agent installed`, then `/multi-agent resume`. The workflow stays paused and does not switch agents |
| `agent_readiness` timeout | The agent is probably waiting at a sign-in or first-run prompt. Open its tab in Orca |
| `task_not_startable` | A decision gate is waiting for your answer |
| `runtime_access_denied` in a Codex worker | Codex runs in a sandbox that blocks Orca's socket. Start it from Orca with its default settings |
| `zsh: command not found: orca orchestration` | The command was stored in a variable; zsh does not split it. Type it out |
| `STALE` from `evidence.sh check` | The content changed after that check or review. Run it again |
| `command changed the worktree` | A check writes files Git does not ignore. Ignore them or commit them as part of the change |
| A session ended midway | `/multi-agent resume`, in the same project |

### Limitations

- **Reviewers are read-only by instruction, not by a sandbox.** Orca has no read-only option for workers, and Codex's own read-only sandbox blocks the connection it needs to report. A review during which the content changed is detected and voided, but not prevented.
- **"Never merge without approval" is a rule the agents follow, not a technical barrier.** They run with your credentials. Use branch protection for a hard guarantee.
- The coordinator must run inside Orca; elsewhere it is not woken when workers report.
- Ignored files are not part of the fingerprint, and uncommitted changes inside submodules are refused.

What has actually been run, and what has not: [tests/RESULTS.md](tests/RESULTS.md).

### License

[MIT](LICENSE)

### Develop

```bash
bash tests/evidence.test.sh                          # deterministic, about 3 seconds
bash tests/run-scenarios.sh skill /tmp/scenarios     # asks Claude; uses your subscription
bash tests/make-fixtures.sh /tmp/fixtures            # disposable repositories for live runs
```
