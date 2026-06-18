---
name: dispatch
description: "Autonomous backlog dispatcher: grab cards from the Project board's Todo column and launch headless implementers for them, reconciling the Kanban from issue/PR state. One tick per invocation — run on a loop with `/loop`. Triggers on: 'dispatch', 'run the dispatcher', 'work the backlog', 'auto-implement todo'."
argument-hint: "[--dry-run] | status"
allowed-tools: [Bash, Read]
---

# Backlog Dispatcher

A controller that turns the GitHub Project board into a work queue. Each
invocation is **one tick**: it reconciles the Kanban from ground truth,
then grabs any card sitting in **Todo** whose dependencies are met and
launches a headless implementer for it. You watch it all happen on the
board (cards move Todo → In Progress → In Review → Done), in the
per-ticket logs, and in the PRs that open.

The human stays in control of *what* runs: a card is only picked up once
it's in the **Todo** column. Park work in **Backlog** until you want it
built — moving a card to Todo is the "go" signal. See
`.claude/WORKFLOW.md` for the board model.

## Two ways the work gets kicked off (both shown in the demo)

- **Manually:** run `/epic start <n>` + `/epic run <n>` (or `/implement
  <n>`) yourself, right now. Direct, you watch it live.
- **By the loop:** move the card to Todo and let the dispatcher grab it on
  its next tick. Same skills, just triggered by the board.

The dispatcher and a manual run coexist — the dispatcher skips any card
that already has a live implementer, an open PR, or an existing epic
integration branch, so it never double-dispatches what you started by
hand.

## Arguments (`$ARGUMENTS`)

- *(none)* — run one tick: reconcile, then dispatch ready Todo cards up to
  the concurrency cap (only if autonomy is enabled — see below).
- `--dry-run` — reconcile and print what it *would* dispatch, but launch
  nothing. Use this to preview before turning the loop on.
- `status` — report only: the board grouped by column, which implementers
  are live (lock files with running PIDs), and recent log tails. No
  changes, no launches.

## Enabling autonomous launching (you opt in, explicitly)

By default the dispatcher reconciles the board and shows what it *would*
do, but **launches nothing** — because the implementers it spawns run
unattended and would otherwise need a permission mode that lets them run
`git`/`gh`/`cargo` without prompting. That's your call, not a silent
default. To let it actually launch, set the permission mode you're
comfortable with when you run the loop:

```
# you approve nothing; fully hands-off:
DISPATCH_PERMS=bypassPermissions /loop 5m /dispatch
# or auto-accept edits but still prompt on shell commands:
DISPATCH_PERMS=acceptEdits /loop 5m /dispatch
```

With `DISPATCH_PERMS` unset, `/dispatch` behaves as a safe dry-run for the
launch step (it still reconciles the board live).

## How a tick works (the engine is `.claude/scripts/dispatch.sh`)

1. **Reconcile** every card's Status from truth — issue closed → Done;
   open PR on its `feat/<n>-*` branch → In Review; a live dispatched
   implementer → In Progress. It does not overwrite a human's
   Backlog/Todo placement.
2. **Find ready cards:** in Todo, open, labeled `sprint` or `epic` (child
   `feature` issues are driven by their epic's run, not dispatched
   directly), with every `Depends on:` issue closed, and no live
   implementer / open PR.
3. **Respect the cap** (`DISPATCH_MAX`, default 2 concurrent). Extra ready
   cards wait for a free slot.
4. **Dispatch** (only when `DISPATCH_PERMS` is set): move the card to In
   Progress, add the `in-progress` label, and launch a headless `claude`
   implementer:
   - sprint ticket → `/implement <n>`
   - epic → `/epic start <n>` (if needed) then `/epic run <n>`, stopping
     before `/epic finish` (a human squashes to main)
   Output goes to `.claude/dispatch/<n>.log`; the PID to `<n>.lock`.

## Procedure for this skill

1. Run the engine and surface its output:
   - `status` → don't run the engine; show `gh project item-list` grouped
     by Status + `ls .claude/dispatch/*.log` with a short tail of each
     live one.
   - `--dry-run` → `.claude/scripts/dispatch.sh --dry-run`
   - default → `.claude/scripts/dispatch.sh` (honors `DISPATCH_PERMS`)
2. Report the tick result: what was reconciled, what was dispatched (with
   the log path to tail), how many slots are busy, what's waiting, and —
   if `DISPATCH_PERMS` was unset — remind the user how to enable launching.
3. If invoked from `/loop`, keep the report to a few lines.

## Alternative: the `dispatch-drain` workflow (one supervised run)

The poll-loop above is the standing, fire-and-forget queue. For the other
mode — *"drain everything ready right now and watch it finish"* — there's a
dynamic workflow at `.claude/workflows/dispatch-drain.js`. Instead of
launching detached `claude` processes, it runs each ready card as an
in-process, worktree-isolated implementer **agent**, looping until the queue
is dry (so cards whose `Depends on:` issues just closed get picked up in a
later round). It's a single bounded run — not a replacement for the loop.

It reads its decisions from the same engine via the read-only
`dispatch.sh --plan-json` mode (emits the plan as JSON, mutates nothing).
You don't run it from a shell — ask Claude to *"run the dispatch-drain
workflow"* and it invokes the `Workflow` tool; watch progress with
`/workflows`. Args (pass as JSON): `dryRun` (compute + report, launch
nothing — diff this against `dispatch.sh --dry-run`), `max` (implementers
per round, default 2), `only` (restrict to specific issue numbers),
`repoDir` (absolute checkout path to operate in; needed when the script
isn't yet on the checkout the workflow's agents run from). The same human
gates apply: Todo = go, never auto-merge, epics stop before `finish`.

## Configuration (env vars)

- `DISPATCH_PERMS` — permission mode for launched implementers. **Unset =
  no launching** (safe). Set to `acceptEdits` or `bypassPermissions` to
  enable autonomous dispatch.
- `DISPATCH_MAX` — max concurrent implementers (default 2).
- `DISPATCH_MODEL` — model for the implementers (default: inherit).
- `DISPATCH_PROJECT` / `DISPATCH_OWNER` / `DISPATCH_REPO` — board location.

## Safety / notes

- Idempotent: re-running a tick won't relaunch a card that's already
  live, has an open PR, or is closed.
- Implementers each work in their own git worktree off `origin/main`, so
  concurrent runs don't collide.
- Implementers never auto-merge to `main`; epics stop before `finish`.
  Merges and epic squashes stay human-gated.
- Dead locks are cleaned each tick; a crashed implementer's card falls
  back to its reconciled state on the next tick.
