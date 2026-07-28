# Multi-Agent Workflow — Conventions

This file is the single source of truth for the agent workflow, which is
now built on [**rig**](https://github.com/agent-rig/rig) — a portable kit of
config-driven skills. The skills (`/rig-issue`, `/rig-sprint`, `/rig-epic`,
`/rig-task`, `/rig-review`, `/rig-debug`, `/rig-spike`, `/rig-tidy`,
`/rig-worktree`) and agents (`architect`, `coder`, `qa`, `reviewer`,
`debugger`) all cite it so the contract is defined once.

**`.rig/config.json`** is the machine-readable profile every rig skill reads
before doing anything project-specific — tracker, branch, test-command, and
agent-name bindings. `AGENTS.md` remains the human-facing stack doc (language,
workspace layout, architecture); `.rig/config.json` is what the skills
actually parse. Edit both together when a convention changes.

## Issue model (GitHub Issues as the tracker)

`tracker.provider: "github"` in `.rig/config.json`. Tickets are plain GitHub
issues — rig's tracker binding has no native sub-issue or Kanban-column
concept, so the board mechanics below are this repo's own layer on top, not
part of rig itself.

| Concept | How it's represented |
|---|---|
| **Ticket** | A GitHub issue. |
| **Epic** | An issue labeled `epic`. `/rig-epic` tracks its children in a local state file **`.rig/epics/<integration-branch>.json`** (not native GitHub sub-issues — see "Epic state" below), and mirrors `Part of #<epic>` into each child's body as the human-readable backup. |
| **Sprint ticket** | An independent issue labeled `sprint` (no parent, lands on the default branch on its own). |
| **Dependency** | A body line `Blocked by: #3, #4` — this is rig's convention (`/rig-sprint` and `/rig-epic` write and read this phrase). `dispatch.sh` also still recognizes the older `Depends on: #N` phrasing from tickets created before this migration. |
| **Priority** | A label: `p1` (urgent) … `p4` (low). |

**Labels are not auto-applied by rig.** `/rig-epic plan` and `/rig-sprint
plan` don't stamp `epic`/`sprint` labels on the items they create — add them
by hand (`gh issue edit <n> --add-label epic|sprint`) right after planning,
or `/dispatch` has nothing to pick up. See `.claude/label-mapping.md`.

### Epic state (replaces the old `.claude/epics/*.md` + sub-issues model)

Each active epic lives in **`.rig/epics/<integration-branch>.json`** (gitignored
— transient coordination state, not project memory):

```json
{
  "parent": "42",
  "parentTitle": "…",
  "integrationBranch": "42-<slug>",
  "whyEpic": "which children interleave and why",
  "children": [
    { "id": "43", "title": "…", "blockedBy": [], "branch": null, "status": "todo|merged" }
  ]
}
```

Integration branch naming is `<parent-slug>-<title-slug>` (e.g. `42-agent-as-definition`)
— note this has **no `epic/` prefix**, unlike this repo's pre-rig convention.
Old `.claude/epics/*.md` files (e.g. `epic-35.md`) are historical artifacts
from before this migration; new epics use the JSON state file exclusively.

### Status mapping (issue state + Project board, no custom workflow needed)

- **Backlog / Todo** → issue open, unassigned.
- **In progress** → issue open, assigned, `in-progress` label, an open
  (often draft) PR linked.
- **In review** → PR open and out of draft.
- **Done** → issue closed.

### Project board columns (the queue)

The GitHub Project's Status field is the Kanban: **Backlog** (parked) →
**Todo** (the human "go" signal) → **In Progress** → **In Review** →
**Done**. `/dispatch` picks up only cards in **Todo**, and reconciles the
other columns from issue/PR truth (branch exists → In Progress; open PR →
In Review; closed → Done) — this reconciliation is **independent of** any
explicit status call, so it keeps working even though rig's skills don't
call `set-status.sh` themselves.

**Who owns each transition:**

- **→ In Progress** and **→ In Review**: rig's skills set their own item's
  tracker state adaptively where `.rig/config.json`'s `tracker.githubIntegration`
  is `false` (this repo's setting) — `/rig-task` Step 1 / Step 5, `/rig-epic
  start` / `next`. They move the tracker's open/closed + label state, not this
  repo's Project-board Status field directly.
- **→ Done**: GitHub's built-in **"Item closed → Done"** workflow (an issue
  closes when its default-branch PR merges via `Closes #N`).
- **Board Status field specifically**: `/dispatch`'s reconcile-from-truth
  tick is the only thing that writes the Project's Status field in this repo
  today — a bash script rather than a skill. It's currently a bridge (see
  "Autonomous execution" below), not a backstop for a primary mechanism,
  since rig's skills don't call `set-status.sh`.

### Labels (see `.claude/label-mapping.md`)

`epic`, `feature`, `bug`, `chore`, `sprint`, `in-progress`, `p1`, `p2`, `p3`, `p4`.

## Branch & PR conventions

`.rig/config.json`'s `vcs.branchConvention` is **`feat/{ticket}-{slug}`**
(deliberately kept close to this repo's pre-rig convention, not rig's own
default `{user}/{ticket}-{slug}`) so `dispatch.sh`/`inspect.sh`'s
`(feat|fix)/<n>-` branch matching keeps working.

- **Feature branch:** `feat/<issue>-<slug>` (e.g. `feat/12-block-codec`).
  The issue number is in the branch name so tooling and humans can trace it.
- **Integration branch (epics only):** `<parent-slug>-<title-slug>`
  (rig's convention — e.g. `42-consensus-core`, no `epic/` prefix). Child PRs
  target this branch; it squashes to the default branch as one PR at the end.
- **PR title:** `type(#N): <summary>` — e.g. `feat(#12): block codec`.
- **PR body** must contain a summary, `Closes #N` (default-branch PRs) or
  `Part of #N` (child PRs into an integration branch), and a test plan.
- **Never auto-merge to the default branch** by default. `/rig-task` and
  `/rig-sprint` open PRs and stop unless `--auto-merge` is explicitly passed
  (only `/rig-epic next` uses it, to land children on the *integration*
  branch — never the trunk).

## The review gate

`/rig-review find` (read-only) walks `.claude/review-patterns.md` — this
repo's existing P0–P3 catalog, still referenced via `.rig/config.json`'s
`review.patternsFile` — against a diff with a fresh-context `reviewer` agent,
twice (a second adversarial pass). `/rig-review fix` drives a `coder` agent
over the findings until clean (`review.bot: "none"` in this repo, so `fix`
always runs the local loop, never polls a hosted bot). `/rig-task` Step 4.5
runs `find` then `fix --source local` before opening a PR; `/rig-epic review`
runs the same two lenses again against the *combined* diff before `finish`.

Outcomes: `clean` (merge-green), `actionable` (findings left, human reviews),
`unresolved`/`timeout` (stops for a human). Same three-way split as before,
just produced by `/rig-review` instead of an inline step.

## Project commands (read from AGENTS.md, mirrored into .rig/config.json)

Skills and agents never hardcode a build/test command. `AGENTS.md` states,
and `.rig/config.json`'s `test.command` mirrors:

- **test command:** `cargo test`
- **lint/format command:** `cargo clippy --all-targets -- -D warnings` and
  `cargo fmt --all --check`
- **build command:** `cargo build`
- stack conventions and where new code lives.

When either changes, update both files together.

## Agents

Unchanged from before this migration: `architect`, `coder`, `qa`, `reviewer`,
`debugger` (`.claude/agents/*.md`) — kept as-is rather than replaced by
rig's own `rig-architect`/`rig-coder`/etc. personas, since they're already
tuned to this repo's stack and conventions. `.rig/config.json`'s `agents`
block maps rig's canonical role names back onto them, so every rig skill
resolves `agents.architect` → `architect`, etc., with no change to the
personas themselves.

## Worktrees

`/rig-worktree` owns the isolated-checkout lifecycle (`.claude/scripts/
setup-worktree.sh` / `remove-worktree.sh`) under `.claude/rig-worktrees/`
(rig's convention, distinct from the pre-migration `.claude/worktrees/` still
used by `/dispatch`'s headless implementers and manual sessions — both exist
side by side; `/rig-task`, `/rig-epic`, `/rig-spike`, and `/rig-tidy` use the
new path). `/rig-task` and `/rig-epic` never inline `git worktree add` — they
delegate, so fetch-before-branch, env-symlinking, and per-worktree `cargo
fetch` live in one place.

## Autonomous execution — current state and where it's going

`/dispatch` (`.claude/scripts/dispatch.sh`) and `/inspect`
(`.claude/scripts/inspect.sh`) are this repo's own bash-based autonomous
layer — polling the Project board's Todo column and launching headless
`/rig-task`/`/rig-epic` sessions, or observing them read-only. Rig itself has
no Kanban-polling concept, so these two skills predate rig and remain
project-specific; they were updated (branch convention, dependency-phrase
regex) to keep working against the new rig-based skills, not replaced by
them.

The intended long-term replacement is a **Smithers durable workflow**,
vendored (draft, unwired) under `.smithers/` — see
`.smithers/RIG-WORKFLOWS.md`. Upstream's `rig-loop.tsx` (an autonomous build
loop, landed but marked a first-pass **SKETCH**) is the closest analog, but
it isn't a drop-in replacement yet: it drains everything ready in a given
scope rather than gating on this repo's Project-board **Todo** column, which
is the human "go" signal `/dispatch` respects. Adopting it means either
accepting that behavior change or fencing every invocation with `scope`.
`/dispatch`/`/inspect` stay the live path until that's resolved.
