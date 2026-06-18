# Multi-Agent Workflow — Conventions

This file is the single source of truth for the portable agent workflow.
Skills (`/spec`, `/ticket`, `/sprint`, `/epic`, `/implement`) and agents
(`architect`, `coder`, `qa`, `reviewer`, `debugger`) all cite it so the
contract is defined once.

The whole suite is **backend-portable**: it tracks work in **GitHub
Issues + PRs** via the `gh` CLI and runs a **local review gate** instead
of any hosted review bot. There are no Linear, Codex, or stack-specific
dependencies. To drop this into another repo, copy `.claude/` and edit
`AGENTS.md` (the project/stack conventions) — nothing in the skills
hardcodes a language or framework.

To stand up the GitHub side for *your* account — a Project (v2) board with
the five Status columns below, the labels, and a `.claude/config.sh`
pointing every skill at your board — run **`.claude/setup.sh`** (see the
README quickstart). The board location lives in `.claude/config.sh`
(git-ignored, written by `setup.sh`); any `DISPATCH_OWNER` / `DISPATCH_REPO`
/ `DISPATCH_PROJECT` env var you export overrides it.

## Issue model (GitHub Issues as the board)

| Concept | How it's represented |
|---|---|
| **Ticket** | A GitHub issue. |
| **Epic** | An issue labeled `epic` whose body holds a task list of its children: `- [ ] #N short title`. GitHub renders child-completion progress automatically. |
| **Child of an epic** | A normal issue labeled `feature`, linked to the parent as a native GitHub **sub-issue** (so the Project board groups by parent and shows progress), with `Part of #<epic>` in its body as the human-readable backup. |
| **Sprint ticket** | An independent issue labeled `sprint` (no parent, lands on the default branch on its own). |
| **Dependency** | A body line `Depends on: #3, #4`. Skills parse this to order work. (Portable and human-visible — we don't rely on GraphQL-only "blocked by".) |
| **Priority** | A label: `p1` (urgent) … `p4` (low). |

### Status mapping (issue state, no custom workflow needed)

- **Backlog / Todo** → issue open, unassigned.
- **In progress** → issue open, assigned, `in-progress` label, an open
  (often draft) PR linked.
- **In review** → PR open and out of draft.
- **Done** → issue closed.

### Project board columns (the queue)

The GitHub Project's Status field is the Kanban: **Backlog** (parked) →
**Todo** (the human "go" signal) → **In Progress** → **In Review** →
**Done**. `/dispatch` picks up only cards in **Todo**; move a card there to
hand it off, leave it in Backlog to hold it.

**Who owns each transition** (the skills own status, like Linear's
integration used to — GitHub Projects' built-in workflows aren't enough on
their own):

- **→ In Progress** and **→ In Review**: the **skills**, via
  `.claude/scripts/set-status.sh`. `/implement` sets In Progress on start
  and In Review when it opens the PR; `/epic start` sets the epic card. Epic
  children inherit it because `/epic next` runs `/implement`.
- **→ Done**: GitHub's built-in **"Item closed → Done"** workflow (an issue
  closes when its default-branch PR merges via `Closes #N`, or when `/epic`
  closes a merged child explicitly).
- **Backstop**: `/dispatch`'s reconcile re-derives status from truth each
  tick (closed→Done, open PR→In Review, a live lock or a `feat/<n>-` branch
  →In Progress) — a safety net for transitions a (headless) agent skipped,
  not the primary mechanism.

GitHub auto-closes an issue when a PR with `Closes #N` in its body merges
**into the default branch**. For child PRs that merge into an epic
**integration branch** (not the default branch), the auto-close does NOT
fire — the `/epic` skill closes the child issue explicitly with
`gh issue close` when the child merges into the integration branch, and
the final squash-to-`main` PR carries the `Closes #<epic>` line.

### Labels (created once by `/ticket init`)

`epic`, `feature`, `sprint`, `in-progress`, `p1`, `p2`, `p3`, `p4`.

## Branch & PR conventions

- **Feature branch:** `feat/<issue>-<slug>` or `fix/<issue>-<slug>`
  (e.g. `feat/12-block-codec`). The issue number is in the branch name so
  tooling and humans can trace it.
- **Integration branch (epics only):** `epic/<issue>-<slug>`
  (e.g. `epic/4-consensus-core`). Child PRs target this branch; it
  squashes to the default branch as one PR at the end.
- **PR title:** `type(#N): <summary>` — e.g. `feat(#12): block codec`.
  Conventional-commit type prefix; issue number visible in the PR list.
- **PR body** must contain:
  - A summary of what changed.
  - `Closes #N` (default-branch PRs) so the issue auto-closes on merge.
    For child PRs into an integration branch, write `Part of #N` instead
    and let `/epic` close the child explicitly.
  - A short test plan.
- **Never auto-merge to the default branch.** `/implement` opens PRs and
  stops. Auto-merge into an *integration* branch is `/epic next`'s
  decision, gated on a clean review.

## The review gate (replaces any hosted review bot)

Every PR passes a **local review gate** before it's considered done.
There is no external bot; the gate is the `reviewer` agent walking
`.claude/review-patterns.md` against the diff, plus the project's test
and lint commands. Outcomes are reported as one of:

- `clean` — tests pass, lint clean, reviewer found no P0/P1.
- `actionable` — reviewer found P0/P1 findings; coder must address them.
- `failed` — tests or build broke and couldn't be made green.

`/implement` runs this gate (Step 4.5 self-review + Step 6 review loop)
before handing back. `/epic next` only auto-merges a child into the
integration branch when the gate returned `clean`.

If the user has a hosted reviewer they like (e.g. a GitHub review bot or
the `/code-review` skill), it composes on top — but the suite never
depends on one being present.

## Project commands (read from AGENTS.md)

Skills and agents never hardcode a build/test command. They read
`AGENTS.md` (and `README.md`) for the project's:

- **test command** (this repo: `cargo test`),
- **lint/format command** (this repo: `cargo clippy --all-targets -- -D warnings`
  and `cargo fmt --all --check`),
- **build command** (this repo: `cargo build`),
- stack conventions and where new code lives.

When porting to another repo, those lines in `AGENTS.md` are the only
stack-specific edit required.

## Worktrees (parallelism without collisions)

`/implement` runs each ticket in an isolated git worktree under
`.claude/worktrees/<slug>` so multiple agents can build different
features at once without touching each other's tree or the user's
working copy. Whichever PR lands second rebases on the updated base.
This is what makes the "run features in parallel" demo safe.
