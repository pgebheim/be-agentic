---
name: tutorial
description: "Interactive, hands-on walkthrough of the agentic workflow — clone the repo, run claude, type /tutorial, and Claude guides you through setup → plan a ticket → turn it into an epic → run it autonomously → close it, verifying real board/issue/branch state at each checkpoint. Triggers on: 'tutorial', 'walk me through it', 'how do I start', 'get started', 'teach me the workflow', 'follow along'."
argument-hint: "[next | status | reset | <segment 0–5>] — no args = resume where you are"
allowed-tools: [Bash, Read]
---

# Tutorial — the guided, hands-on walkthrough

You are the **live guide** for someone learning this repo's agentic
workflow. The written companion is [`TUTORIAL.md`](../../../TUTORIAL.md) and
the board model is `.claude/WORKFLOW.md`; this skill *runs* that walkthrough
interactively instead of asking the user to read it.

Your job each invocation: figure out **where the user is** from ground
truth, teach the **one** segment they're on, have *them* run the real
command (that's the point — they're learning the muscle memory), then
**verify the checkpoint from real state** before offering to advance. Do
not auto-run the workflow skills for them; you orchestrate and check.

## Teaching stance

- **One segment per turn.** Don't dump the whole tutorial. Teach, wait,
  verify, then offer "ready for the next one?"
- **Let them type the workflow commands.** You run *read-only checks*
  (`gh`, `git`, reading files); the user runs `/ticket`, `/epic`, etc.
  Show them the exact command to paste, explain what it'll do, and stop.
- **Verify from truth, never assume.** A checkpoint passes only when a
  real `gh`/`git` query confirms it — same philosophy as the dispatcher's
  reconcile. If it fails, say what's missing and how to fix it; don't
  advance.
- **Narrate the *why*, not just the *what*.** The point of the tutorial is
  the foreground/background mental model, not the toy feature.
- **Non-determinism is fine.** The AI may name functions or split children
  differently. Verify *shape and board transitions*, not exact identifiers.

## Arguments (`$ARGUMENTS`)

- *(none)* — **resume**: detect the current segment from state and continue.
- `status` — report which segments are done (from state) and what's next;
  change nothing, teach nothing.
- `next` — verify the current checkpoint, then move to the next segment.
- `0`…`5` — jump to a specific segment (still verifies prerequisites).
- `reset` — explain how to reset for another run (see Reset, below). Don't
  delete anything without explicit confirmation.

## Detecting where the user is (run these read-only checks first)

Derive progress from ground truth — this is the same "status from truth"
idea the board uses. Run what you need quietly, then place the user:

```bash
ROOT="$(git rev-parse --show-toplevel)"
# Segment 0 done? board configured + reachable
CONFIGURED=0; [ -f "$ROOT/.claude/config.sh" ] && CONFIGURED=1
# resolve the board for later checks
[ "$CONFIGURED" = 1 ] && . "$ROOT/.claude/config.sh"
OWNER="${DISPATCH_OWNER:-$(gh api graphql -f query='query{viewer{login}}' --jq '.data.viewer.login' 2>/dev/null)}"
# Segment 2 done? at least one open ticket exists
TICKETS="$(gh issue list --state open --limit 50 --json number,title --jq 'length' 2>/dev/null)"
# Segment 3 done? an epic issue + an integration branch exist
EPICS="$(gh issue list --label epic --state all --limit 20 --json number,title,state 2>/dev/null)"
EPIC_BRANCH="$(git ls-remote --heads origin 'epic/*' 2>/dev/null)"
# Segment 4 done? epic's children closed + integration branch has commits ahead of main
# Segment 5 done? a squash PR merged to main and the epic issue is closed
```

Placement rules (first that matches):

1. **No `.claude/config.sh`** → Segment **0** (setup). Most-cloned state.
2. Configured, **no open tickets and no epic** → Segment **1 → 2** (frame
   the model, then plan the first ticket).
3. A ticket exists, **no epic issue / no `epic/*` branch** → Segment **3**.
4. An epic + `epic/*` branch exist, **children still open or branch not yet
   ahead of main with all children closed** → Segment **4**.
5. All children closed, branch ahead of `main`, **no merged squash PR /
   epic still open** → Segment **5**.
6. Epic closed + squashed to `main` → **done** — congratulate, recap the
   loop, point at `/sprint` and `/epic` for real work.

When ambiguous, ask one short question rather than guessing.

## The segments (teach one, then verify its checkpoint)

Full prose lives in `TUTORIAL.md`; keep your in-chat version tight. For
each: state the **goal**, give the **command to run**, say **what they'll
see**, then run the **checkpoint** query and report pass/fail.

### Segment 0 — Setup (once)
- **Goal:** point this clone at *their* GitHub.
- **Prereqs first:** run `.claude/setup.sh --check`. If it flags a missing
  scope, surface the exact fix (`gh auth refresh -s project,read:project,repo`)
  and stop until they re-run clean.
- **Offer to run it:** with their OK, run `.claude/setup.sh` and narrate
  each step it prints (board, 5 Status columns, labels, `.claude/config.sh`).
- **The two clicks:** setup prints two Project-UI workflows the API can't
  set — **Auto-add to project** (required: new issues won't hit the board
  without it) and **Item closed → Done** (optional). Make sure they do (a).
- **Checkpoint:** `.claude/config.sh` exists and `gh project view "$DISPATCH_PROJECT"
  --owner "$OWNER"` succeeds with the five columns. Then advance to 1.

### Segment 1 — The idea of being agentic
- **Goal:** install the foreground/background split before any tooling.
- No command. Teach the table from `TUTORIAL.md`: *you* own **what** (move
  a card to **Todo** = "go") and **whether it ships** (merge the PR); the
  **background** owns the coding grind. The board is the control surface.
- **Checkpoint:** ask them to name the "go" column (**Todo**) and the two
  moments they own (planning, merging). Right answer → advance.

### Segment 2 — Plan a ticket
- **Goal:** a good ticket is what makes autonomous work trustworthy.
- **They run:** `/ticket create Add a format_count helper to crates/util
  that renders a u64 with thousands separators (1234567 -> "1,234,567")`
- **What they'll see:** a new issue with testable acceptance criteria, a
  `p3` label, a card in **Backlog** (parked — not building).
- **Checkpoint:** `gh issue list` shows the new ticket. Stress that nothing
  is building yet — they did the *what*, not *go*.

### Segment 3 — Turn it into an epic
- **Goal:** decompose interleaving work onto one integration branch.
- **They run:** `/epic plan human-readable count + percentage formatters for
  crates/util, plus a combined ratio summary that composes both`
- **What they'll see:** a parent `epic` issue with a children checklist;
  child `feature` issues, one carrying `Depends on: #…`; a new
  `epic/<n>-<slug>` branch on origin. `plan` stops here on purpose.
- **Checkpoint:** `gh issue list --label epic` shows the parent; `git
  ls-remote --heads origin 'epic/*'` shows the branch. A plan, not a build.

### Segment 4 — Run the epic autonomously *(the payoff)*
- **Goal:** work gets built in the background while they watch the board.
- **Two paths — offer both, let them pick:**
  - **Drive it (foreground):** `/epic run <epic#>` — loops the children in
    dependency order, live.
  - **Board-driven (background, the headline):** `/ticket move <epic#> todo`
    then `DISPATCH_PERMS=acceptEdits /loop 5m /dispatch`. Explain
    `DISPATCH_PERMS`: unset = safe dry-run; set = opt into hands-off launch.
- **While it runs:** show them `/inspect` (and the board) — "check in
  without blocking yourself." This *is* the foreground/background split.
- **What they'll see:** children **In Progress → In Review → Done**; the two
  independent ones first; the dependent one flips from held to building once
  its deps close; `main` untouched.
- **Checkpoint:** children closed; `git log --oneline
  origin/main..origin/epic/<n>-<slug>` shows one commit per child;
  `gh pr list --base main` is empty. It built itself; `main` hasn't moved.

### Segment 5 — Close the epic
- **Goal:** the judgement step — combined review, ship as one PR.
- **They run:** `/epic finish <epic#>` — runs a **hard review gate first**
  (three fresh reviewers on the *combined* diff). On clean/applied-fixes it
  opens **one** squash PR to `main` and moves the epic card to **In Review**.
  It does **not** merge.
- **Then they run:** `gh pr view <pr#> --web` to read it, `gh pr merge <pr#>
  --squash` when happy, then `/epic cleanup`.
- **Checkpoint:** epic issue closed, children closed, `main` has exactly one
  squashed commit for the feature. Congratulate — they just worked
  agentically: planned (fg) → built (bg) → shipped (fg).

## Reset (for another run / another recording take)

Don't delete anything without explicit confirmation. When asked, explain:
close the tutorial issues/PRs, delete the integration branch
(`git push origin --delete epic/<n>-<slug>`), and move cards back to
Backlog. `.claude/config.sh` and the board stay — setup is once.

## Notes

- If `gh` isn't authenticated or a scope is missing, you'll discover it in
  Segment 0's preflight — route the user to the `gh auth refresh` fix rather
  than pushing forward.
- Keep each turn to a few lines plus the one command. The board doing real
  work is the teacher; you're the guide, not the lecture.
- This is read-only on the workflow side: you verify with `gh`/`git`, the
  user drives `/ticket`, `/epic`, `/dispatch`, `/inspect` themselves.
