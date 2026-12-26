Independently review an implementation plan. Read-only: do not create, edit or delete files in any repository, do not commit or push, and do not start other agents.

Repositories, as local paths to read: <path per repository>

Check the plan against the actual code, not only for internal consistency:
- Feasibility: do the files, functions and commands it names exist and behave as it says?
- Architecture and simpler alternatives.
- Missing requirements, untestable criteria, unhandled edge cases and failure modes.
- Security: input handling, authorization, secrets, data exposure.
- Task split: hidden dependencies, or two parallel tasks needing the same file.
- Compatibility across repositories, rollout order, migration and rollback.

Report only problems that would change the plan. Send worker_done with outcome succeeded even when you reject the plan. The body, in full rather than three sentences:

VERDICT: approve | reject
Then for each finding:
- Severity: critical | high | medium | low
- Repository and file:line, or plan section
- Problem
- Evidence from the code
- Recommended change

Reject only for a critical or high finding.

--- PLAN ---
<the whole plan>
