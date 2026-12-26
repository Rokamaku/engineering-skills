<Goal in one sentence.>

You are in an isolated Git worktree of <repository>. Work only here. First read <instruction files, such as AGENTS.md> and follow them.

Context: <only what this task needs: the relevant decisions and the exact contracts from the plan>

Acceptance criteria:
- <AC…>

Files you may change: <explicit list, including the test files>
You need another file, or the task cannot be done as described: ask with `ask`, end your turn, and wait for the answer.

Requirements:
- Write or update tests that would fail without your change, covering <edge and failure cases>.
- Match the conventions of the surrounding code. No unrelated refactoring, no new dependencies unless listed here: <none>.
- Do not skip, delete or weaken tests or check configuration to get a pass.
- Leave your changes uncommitted. Do not commit, push, open or merge pull requests, deploy, or start other agents.

Before reporting, run: <exact commands>

Finish with worker_done. The body: files changed, what each test proves, the commands you ran with their results, and anything incomplete or uncertain. Never report a check you did not run.
