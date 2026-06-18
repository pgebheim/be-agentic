# Portable multi-agent dev workflow

A self-contained `.claude/` suite that runs a full ticket → code → review
→ merge loop with multiple agents — backed by **GitHub Issues + PRs** and
a **local review gate**, with **no external tracker or hosted review
bot**. Drop it into any repo; edit `AGENTS.md` for the stack and you're
running.

It's a portable distillation of an internal Linear+Codex workflow. The
swaps that make it portable:

| Internal version | Portable version |
|---|---|
| Linear (tickets) | GitHub Issues via `gh` |
| Codex review bot | local `reviewer` agent + project test/lint commands |
| Hardcoded stack (Bun/Supabase) | read from `AGENTS.md` |
| Project-memory integration-branch notes | `.claude/epics/*.md` |

## The pieces

**Skills** (`/name`, in `.claude/skills/`):

- **`/tutorial`** — interactive, hands-on walkthrough of this whole
  workflow for newcomers. Detects where you are from real board/branch
  state, teaches one segment at a time (setup → ticket → epic → run →
  close), and verifies each checkpoint. Written companion: `TUTORIAL.md`.
- **`/spec`** — write/refine `specs/prd.md`, the project goal everything
  decomposes from.
- **`/ticket`** — CRUD on the GitHub-Issues board (`init` creates labels).
- **`/sprint`** — decompose a feature into *independent* issues, run them
  in phased dependency order (parallel within a phase).
- **`/epic`** — decompose an *interleaved* feature into a parent + child
  issues, stack child PRs on an integration branch, multi-agent review,
  squash to the default branch.
- **`/implement`** — take one issue end-to-end: spec review → TDD
  (red→green) → pre-PR self-review → PR → review gate. Never auto-merges
  to the default branch.
- **`/dispatch`** — autonomous backlog controller. Grabs cards from the
  Project board's **Todo** column and launches headless implementers for
  them, reconciling the Kanban from issue/PR state. Run it on a loop
  (`/loop 5m /dispatch`) and steer by moving cards into Todo.
- **`/inspect`** — read-only status of in-flight work. Aggregate
  (`/inspect`) or deep dive (`/inspect <n>`): live worktree diff +
  streamed activity + board + PR. Mutates nothing. For a continuous view,
  `.claude/scripts/inspect.sh --watch` renders a pretty live dashboard
  (Rust `tools/dash`) in a dedicated pane — refreshes in place, no model
  cost.

**Agents** (`.claude/agents/`): `architect` (plan/decompose), `coder`
(implement, test-first), `qa` (write tests), `reviewer` (the review
gate), `debugger` (root-cause).

**Shared contracts:**

- **`.claude/WORKFLOW.md`** — the issue model, branch/PR conventions, and
  review gate, defined once. Every skill cites it.
- **`.claude/review-patterns.md`** — the finding catalog the reviewer
  walks.
- **`AGENTS.md`** (repo root) — the stack and the four project commands
  (build/test/lint/format). The one file you edit when porting.

## The loop

```
/spec "<goal>"                 → specs/prd.md with tagged features
/ticket init                   → create board labels (once)
/epic plan "<feature>"         → parent + children, integration branch cut
   /epic run                   → implement each child in parallel-safe worktrees
   /epic review                → fresh-context multi-agent review of the merged shape
   /epic finish                → squash-to-default PR (you merge)
# or, for independent work:
/sprint plan "<feature>"       → independent issues
   /implement 12  /implement 13  /implement 14   ← run in parallel
# or, hands-off — let the board drive:
DISPATCH_PERMS=bypassPermissions /loop 5m /dispatch
   move a card into Todo        → the dispatcher grabs it next tick
```

## Board as a queue (GitHub Project)

The Project board is the backlog **and** the work queue. Columns:
**Backlog** (parked) → **Todo** (the human "go" signal) → **In Progress**
(implementer live) → **In Review** (PR open) → **Done** (merged/closed).
`/dispatch` only picks up cards in **Todo**, and reconciles the other
columns from issue/PR truth. Epics link their children as native GitHub
**sub-issues**, so the board shows parent grouping and progress bars.

## Parallelism

Each `/implement` runs in its own git worktree under
`.claude/worktrees/`, so several features build at once without touching
each other's tree or your working copy. Whichever PR lands second rebases
on the updated base. That's the "watch the agents build in parallel"
demo: independent issues in a sprint phase, or `/epic run` chewing
through children.
