# CLAUDE.md

This repo uses a portable multi-agent workflow in `.claude/`. Start here:

- **`.claude/README.md`** — the skills/agents and how the loop runs.
- **`.claude/WORKFLOW.md`** — the GitHub-Issues board model, branch/PR
  conventions, and the local review gate.
- **`AGENTS.md`** — the stack and the four project commands
  (build/test/lint/format). Always read this before writing code.
- **`specs/prd.md`** — what we're building and why.

The board is GitHub Issues (`gh`). There is no external tracker and no
hosted review bot — the `reviewer` agent plus the project's test/lint
commands are the review gate.

**This repo doubles as an interactive tutorial.** If the user seems to be
a newcomer following along (they greet you, ask how to start, or there's no
`.claude/config.sh` yet — meaning the board isn't wired to their account),
offer to run **`/tutorial`** — it walks them through setup → plan a ticket →
turn it into an epic → run it autonomously → close it, verifying real board
state at each step. The written version is `TUTORIAL.md`.
