# Phase details

## Splitting work

Each task owns an explicit list of files in one repository. Tasks may run at the same time only when no file appears in both lists; shared files such as manifests, lockfiles, generated code, route tables and snapshots count. When two tasks need the same file, make one depend on the other or merge them. Prefer fewer, larger tasks: every worker re-reads the codebase.

Across repositories, the producer of a contract comes before its consumers unless the plan fixes the contract precisely enough to build both sides at once.

## Worktrees

Each repository has one **main task worktree**. Verification, review, remediation and delivery happen there.

- **One task, or tasks in sequence:** all in the main task worktree. The next task starts there with `--worktree 'id:…'` after you have verified the previous one, so it sees the earlier changes without any commit.
- **Parallel tasks in one repository:** the first creates the main worktree, each other task gets its own `new-child` worktree from the same `BASE`. When all are verified, combine them into the main worktree.

Workers do not commit. To combine a finished side worktree, apply its exact content as a patch (worktrees of one repository share their objects):

```bash
tree=$(bash "${CLAUDE_SKILL_DIR}/scripts/evidence.sh" tree <side-worktree>)
git -C <main-worktree> diff --binary <BASE> "$tree" >"<state>/<task>.patch"
git -C <main-worktree> apply --check "<state>/<task>.patch" && git -C <main-worktree> apply "<state>/<task>.patch"
```

If `--check` fails, file ownership was violated: send the conflict to the implementer. Do not resolve it yourself. After combining, run every check again in the main worktree; results from the side worktrees do not carry over.

## After an implementation report

1. `git -C <worktree> status --porcelain` and `git -C <worktree> diff <BASE> "$tree" --stat`: every changed file must be in the task's list. An extra file is a scope violation: have it reverted, or approve the expansion (with the user when `approvals.scope_expansion` is true) and note it.
2. Look for skipped or weakened tests, changed check configuration, and disabled rules. Treat each as a failed check until justified.
3. Run the checks through `evidence.sh run`, using the repository's own commands. Wrap a pipeline or several commands as `-- bash -c '…'`.

A check that also fails on an untouched `BASE` worktree is a pre-existing failure. Prove it there, record it, and ask the user whether to accept it. If a check needs a service or secret you do not have, record it as not run; do not call it passed.

`evidence.sh run` fails a command that changes files Git tracks or would track. If a check legitimately generates such files, they are part of the change and belong to an implementer task.

## Reviews

- The reviewer receives the plan's requirements and decisions, the acceptance criteria, `BASE`, the tree hash and the check results. Leave out implementation chat and your own opinion of the code.
- Orca has no read-only flag for workers, so the reviewer's read-only status is an instruction, checked afterwards: `evidence.sh review` voids the verdict if the content changed. If it did, inspect the difference, have the implementer restore the reviewed content, and start a new reviewer.
- The report must start with the worktree path and the tree hash the reviewer saw. If they do not match what you dispatched, discard the review.
- You decide on findings. Reproduce or read the evidence, then accept, or reject with a written reason in the state file. An open finding at a blocking severity makes the gate `fail`. Never downgrade a security finding to pass a gate; ask the user.
- Gate names: `code-review`, `security-review` (Deep only), `integration-review`.

**Integration review** runs last, once every repository has passed its own review. Start one reviewer in one of the main worktrees and give it the path, `BASE` and tree of each repository. It covers API contracts, schema compatibility, deployment order, configuration consistency and what happens while only some repositories are deployed. Record the verdict once per repository, so a later change in any of them blocks delivery until the integration review is repeated.

## Remediation

Send the accepted blocking findings, verbatim, to the implementer:

- Its worker still listed: `send --to dispatch:<dispatch_id>`, which continues it in its own worktree with its context.
- Otherwise, or if its worktree was a side worktree already combined: a new task from the implement template, started in the main worktree.

Every round gets new check results and a **new** reviewer, who is told the earlier findings and asked to review the whole change again. Record the cycle number before you start the round. At the limit, stop and give the user the open findings, what was tried, and the options: another round, accept the risk, change the approach, or abandon.

## Delivery

1. `evidence.sh check` exits 0 for every repository with every required gate, including reviews. `not applicable` gates are listed in the report, not in the command.
2. Give the user the report, then ask for the approvals still needed. Record each approval in the state file in the user's words.
3. **Commit** (authorized): on the worktree's own branch, following the repository's commit conventions. Then run `evidence.sh check` again: committing the reviewed content leaves the tree hash unchanged. If a commit hook rewrote files, the check says STALE: return to verification.
4. **Pull request** (authorized): push only the task branch, then `gh pr create`. Put the evidence, risks and rollback in the body. For several repositories, link them to each other and state the merge order and why. Open dependent ones as drafts.
5. **Merge, deploy, release:** a separate request for each, after the pull requests exist, naming the consequences such as an automatic deployment. Without an explicit yes, stop here: open pull requests are a finished result.

Release kept-open workers. Leave worktrees in place until the user has the result; remove one with `orca worktree rm` only when asked, and never with `--force` on your own decision.
