# Portable multi-agent dev workflow — built on rig

A `.claude/` suite that runs a full ticket → code → review → merge loop with
multiple agents — backed by **GitHub Issues + PRs** and a **local review
gate**, with **no external tracker or hosted review bot**. The core skills
are vendored, config-driven procedures from
[**rig**](https://github.com/agent-rig/rig); this repo's own
Project-board-as-queue automation (`/dispatch`, `/inspect`) sits on top.

Config lives in **`.rig/config.json`** — the profile every rig skill reads
instead of hardcoding a stack. `AGENTS.md` is still the human-facing stack
doc; the two should agree. See `.claude/WORKFLOW.md` for the full contract
(issue model, branch/PR conventions, the review gate, the epic state file).

## The pieces

**Skills** (`/name`, in `.claude/skills/`), from rig:

- **`/rig-issue`** — CRUD on GitHub Issues (create/show/board/move/edit/deps).
- **`/rig-sprint`** — decompose a feature into *independent* tickets, run
  them in phased dependency order (parallel within a phase).
- **`/rig-epic`** — decompose an *interleaved* feature into a parent + child
  tickets, stack child PRs on an integration branch, multi-lens review,
  squash to the default branch. State lives in `.rig/epics/*.json`, not
  GitHub sub-issues.
- **`/rig-task`** — take one ticket (or an ad-hoc description) end-to-end:
  spec review → TDD (RED→GREEN→REFACTOR) → pre-PR self-review → PR → review
  loop. Never auto-merges unless `--auto-merge` is passed.
- **`/rig-review`** — the review gate, standalone: `find` (read-only P0–P3
  triage) and `fix` (drive findings to convergence). `/rig-task` and
  `/rig-epic` both delegate to it.
- **`/rig-worktree`** — isolated git worktree lifecycle: create (fetch,
  branch, symlink env, install), list (with PR state), remove (skip if dirty).
- **`/rig-debug`**, **`/rig-spike`**, **`/rig-tidy`** — root-cause debugging,
  throwaway prototyping, and post-merge cleanup passes. New capabilities this
  repo didn't have before the rig migration.

Project-specific, no rig equivalent:

- **`/spec`** — write/refine `specs/prd.md`, the project goal everything
  decomposes from.
- **`/dispatch`** — autonomous backlog controller. Grabs cards from the
  Project board's **Todo** column and launches headless `/rig-task`/
  `/rig-epic` sessions, reconciling the Kanban from issue/PR state. Run it on
  a loop (`/loop 5m /dispatch`) and steer by moving cards into Todo. See
  "Autonomous execution" in `.claude/WORKFLOW.md` for its relationship to
  the (draft, unwired) Smithers layer under `.smithers/`.
- **`/inspect`** — read-only status of in-flight work: aggregate or deep
  dive, live worktree diff + streamed activity + board + PR. Mutates
  nothing. `.claude/scripts/inspect.sh --watch` renders a live dashboard.

**Agents** (`.claude/agents/`, unchanged by the migration): `architect`
(plan/decompose), `coder` (implement, test-first), `qa` (write tests),
`reviewer` (the review gate), `debugger` (root-cause). `.rig/config.json`'s
`agents` block points rig's skills at these names.

**Shared contracts:**

- **`.claude/WORKFLOW.md`** — the issue model, branch/PR conventions, the
  review gate, and the epic state file, defined once. Every skill cites it.
- **`.claude/review-patterns.md`** — the P0–P3 finding catalog `/rig-review`
  walks (`.rig/config.json`'s `review.patternsFile`).
- **`.claude/label-mapping.md`** — type/shape/priority → GitHub label
  mapping (`.rig/config.json`'s `tracker.labelMapFile`).
- **`AGENTS.md`** (repo root) — the stack and the four project commands.
  Mirrored into `.rig/config.json`'s `test`/`runtime` blocks.
- **`.rig/config.json`** — the machine-readable profile every rig skill
  reads: tracker binding, branch convention, test command, agent names.

## The loop

```
/spec "<goal>"                 → specs/prd.md with tagged features
/rig-epic plan "<feature>"     → parent + children, integration branch cut
   /rig-epic run               → implement each child in parallel-safe worktrees
   /rig-epic review            → fresh-context multi-agent review of the merged shape
   /rig-epic finish            → squash-to-default PR (you merge)
# or, for independent work:
/rig-sprint plan "<feature>"   → independent tickets
   /rig-task 12  /rig-task 13  /rig-task 14   ← run in parallel
# or, hands-off — let the board drive:
DISPATCH_PERMS=bypassPermissions /loop 5m /dispatch
   move a card into Todo        → the dispatcher grabs it next tick
   (label it epic/sprint by hand first — rig doesn't auto-apply those)
```

## Board as a queue (GitHub Project)

The Project board is the backlog **and** the work queue — this repo's own
layer, not part of rig. Columns: **Backlog** (parked) → **Todo** (the human
"go" signal) → **In Progress** (implementer live) → **In Review** (PR open)
→ **Done** (merged/closed). `/dispatch` only picks up cards in **Todo**, and
reconciles the other columns from issue/PR truth.

## Parallelism

Each `/rig-task`/`/rig-epic` run gets its own git worktree under
`.claude/rig-worktrees/` (rig's convention) via `/rig-worktree`; `/dispatch`'s
headless implementers still use `.claude/worktrees/` (the pre-migration
path) — both exist side by side. Whichever PR lands second rebases on the
updated base. That's the "watch the agents build in parallel" demo:
independent tickets in a sprint phase, or `/rig-epic run` chewing through
children.

## What changed in the rig migration

- `ticket`/`epic`/`sprint`/`implement` → `rig-issue`/`rig-epic`/`rig-sprint`/
  `rig-task` (full replace, not a wrapper).
- Epics: native GitHub sub-issues → a local `.rig/epics/*.json` state file;
  integration branches dropped the `epic/` prefix (`<parent>-<slug>`, not
  `epic/<parent>-<slug>`).
- Dependency phrasing: `Depends on: #N` → `Blocked by: #N` (rig's
  convention; `dispatch.sh` still parses both).
- New capabilities gained for free: `/rig-debug`, `/rig-spike`, `/rig-tidy`,
  standalone `/rig-worktree`.
- `/dispatch`/`/inspect` are unchanged in behavior but are now explicitly
  documented as a bridge, pending a Smithers-based replacement (`.smithers/`,
  draft/unwired — see `.smithers/RIG-WORKFLOWS.md`).
