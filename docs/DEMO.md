# Demo runbook — multi-agent development workflow

This walks the team through building software with a fleet of agents,
driven by a GitHub-Issues board and a portable `.claude/` skill suite.
Two paths: **manual** (you drive each step) and **autonomous** (the board
drives a dispatcher loop). They coexist.

## Before you start

- `gh auth status` — logged in, with the `project` scope
  (`gh auth refresh -s project` if not).
- Rust toolchain (`cargo`) and Node (`npm`) installed.
- Repo: `pgebheim/be-agentic`. Board:
  https://github.com/users/pgebheim/projects/1
- Set the push identity once so spawned agents can push:
  `git config user.email "<id>+<user>@users.noreply.github.com"`.

## The map (what to show first)

1. **The board.** Open the Project. Columns: **Backlog → Todo → In
   Progress → In Review → Done**. Everything parked in Backlog; Todo
   empty. Epics (#5 chain, #9 validator, #13 indexer) track their children
   in `.rig/epics/<integration-branch>.json`, with `Part of #<epic>` in
   each child's body as the human-readable backup (no native GitHub
   sub-issue progress bar — that's rig's tracking model, not this repo's).
2. **The spec.** `specs/prd.md` — the goal and features F1–F6 that became
   the board.
3. **The suite.** `.claude/README.md` — the skills and agents. Point out
   it's portable: GitHub Issues + a local review gate, no external
   tracker or hosted bot; `AGENTS.md` is the only stack-specific file.

## Path 1 — Manual (drive an epic yourself)

Show the integration-branch flow on one epic. In the repo:

```
/rig-epic start 5      # cuts 5-…, an integration branch off main
/rig-epic run 5        # implements children #6→#7→#8 in order,
                       # each as a child PR stacked on the integration branch
```

What the audience sees: each child runs the full `/rig-task` loop
(architect + qa spec review → red tests → green code → review gate →
PR). Children merge into the integration branch as they go clean. When
the queue empties:

```
/rig-epic review 5     # fresh-context multi-agent review of the merged shape
/rig-epic finish 5     # opens the squash-to-main PR — you eyeball + merge
```

For a shorter manual beat, run a single ticket instead: `/rig-task <n>`.

## Path 2 — Autonomous (the board drives a dispatcher)

Show that moving a card is the only human action needed.

1. On the board, drag an epic (e.g. **#9 validator**) from **Backlog**
   into **Todo**. Leave **#13** in Backlog as "not ready yet."
2. Start the loop (opt into unattended autonomy explicitly):

   ```
   DISPATCH_PERMS=bypassPermissions /loop 5m /dispatch
   ```

3. Within a tick, watch the card move **Todo → In Progress** as the
   dispatcher spawns a headless implementer for it. The implementer opens
   PRs; when one is open the card reconciles to **In Review**; when work
   merges/closes it lands in **Done**.

Drop the interval for a self-paced loop (`/loop /dispatch`), or run a
single tick with `/dispatch`. Preview without launching: `/dispatch
--dry-run`. Current state any time: `/dispatch status`.

## What to point at while it runs (inspection)

- **The Kanban** — cards moving across columns in real time.
- **Per-ticket logs** — `tail -f .claude/dispatch/<n>.log` for any
  dispatched implementer.
- **Background sessions** — `claude agents` shows live sessions you can
  **peek** (Space) or **attach** (Enter) to and steer, then **detach**
  (←) to leave running.
- **PRs** — https://github.com/pgebheim/be-agentic/pulls opening live.

## The punchline

- One person moves cards on a board; a fleet of agents turns them into
  reviewed PRs, in parallel, each isolated in its own git worktree.
- The manual and autonomous paths use the **same** skills — the loop just
  pulls the trigger for you. The dispatcher skips anything you started by
  hand, so they never collide.
- Nothing merges to `main` without a human: implementers open PRs, epics
  stop before the squash. The gates stay yours.

## Knobs

- `DISPATCH_MAX` — concurrent implementers (default 2).
- `DISPATCH_PERMS` — unset = safe dry-run; `acceptEdits` or
  `bypassPermissions` to enable launching.
- `DISPATCH_MODEL` — model for the implementers.
