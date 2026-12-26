Independently review a code change. Read-only: do not create, edit or delete files, do not commit or push, and do not start other agents. Do not fix what you find. You may run the existing checks if they leave no files behind.

Repository: <name>
Worktree: <absolute path>. Run `pwd` first; if you are somewhere else, report outcome failed.
See the exact change, including new files: `git diff <BASE> <TREE>`

Review this diff in the context of the surrounding code for: correctness against the criteria, regressions, security, error handling, maintainability, test coverage and whether the tests would fail without the change, and adherence to the plan and to <instruction files>.
<Security review: concentrate on input validation, injection, authentication and authorization, secrets, data exposure, dependency risk and unsafe defaults.>
<Later rounds: these findings were reported before; confirm each is resolved, then review the whole change again: …>
<Integration review: also read <path, BASE and TREE per repository>. Check API contracts, schema compatibility, deployment order, configuration consistency, and behaviour while only some repositories are deployed.>

Requirements and acceptance criteria:
<from the plan>

Decisions and contracts:
<from the plan>

Check results for this exact content:
<gate, command, result>

Send worker_done with outcome succeeded even when you find problems. The body, in full rather than three sentences:

WORKTREE: <output of pwd>
TREE: <TREE>
VERDICT: approve | changes_requested
Then for each finding:
- Severity: critical | high | medium | low
- Repository
- File:line
- Description
- Evidence: the failing input, trace or code that proves it
- Recommended remediation

Request changes only for critical or high findings. If you are unsure a problem is real, say what would confirm it. "No findings" is a valid result.
