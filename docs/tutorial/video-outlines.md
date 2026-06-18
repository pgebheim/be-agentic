# Video series — narration outlines

Shooting outlines for the "working agentically" series. Companion to the
written [TUTORIAL.md](../../TUTORIAL.md). Six short videos: a setup primer
plus the five the series is built around.

Conventions in these outlines:
- **[SHOW]** = what's on screen. **[SAY]** = narration beat. **[WATCH]** = a
  live-demo gotcha to plan around.
- Keep each video tight; the board doing real work is the star, not the talking.
- Two-pane layout suggested: terminal (Claude Code) on the left, the GitHub
  Project board in a browser on the right, so viewers see cards move as you talk.

---

## Video 0 — Setup (≈4–5 min)

**Goal:** viewer ends with their own repo + a provisioned board, ready to follow.

- [SAY] "This repo is also a tutorial. Use it as a template, run one script,
  and you'll have your own copy wired to your own GitHub board."
- [SHOW] GitHub → **Use this template** → create their repo → `git clone`.
- [SAY] Prerequisites, briefly: `gh` ≥ 2.20, logged in, with `repo` + `project`
  scopes. "Token logins often miss `project` — the script tells you if so."
- [SHOW] `.claude/setup.sh --check` → all green. Call out the scope line.
- [WATCH] If a scope is missing on camera, that's a *feature* — show the
  `gh auth refresh -s project,read:project,repo` fix, then re-run.
- [SHOW] `.claude/setup.sh` → narrate each step as it prints (board created,
  5 Status columns, labels, `.claude/config.sh`).
- [SHOW] Open the board URL → the two clicks (Auto-add; Item closed → Done).
- [SAY] "And here's the shortcut for everything that follows — you don't have to
  remember any commands."
- [SHOW] `claude` → type **`/tutorial`** → Claude greets them, detects they're
  freshly set up, and offers to start Segment 1. "From here Claude itself is the
  guide: it knows where you are and what's next. Follow the videos, or just let
  Claude lead — same flow."
- [SAY] Landing line: **"One script, and the whole workflow now points at *your*
  board. That's the last bit of setup — everything from here is the actual loop."**

---

## Video 1 — The idea of being agentic (≈3–4 min)

**Goal:** install the foreground/background mental model before any tooling.

- [SAY] "Being agentic isn't dumping everything on the AI. It's putting the
  right work in the right place."
- [SHOW] The foreground/background table (from TUTORIAL.md). Read the split:
  *you* own planning and merging; the *background* owns the coding grind.
- [SHOW] The board with its five columns empty. "This is the control surface.
  One column is special: **Todo** is your go signal."
- [SAY] The two moments that stay yours: choosing **what** (move to Todo) and
  **whether it ships** (merge the PR). Everything between runs itself.
- [SAY] "You don't babysit a 20-minute agent. You send it to the background and
  glance at the board — or run `/inspect` — whenever you want."
- [SAY] Landing line: **"Foreground for judgement. Background for grind. The
  board keeps them in sync."**

---

## Video 2 — Plan a ticket (≈4–5 min)

**Goal:** show that good autonomous work starts with a good ticket.

- [SAY] "Before any agent builds anything, we plan. Watch how little I type."
- [SHOW] In Claude Code:
  `/ticket create Add a format_count helper to crates/util that renders a u64
  with thousands separators (1234567 -> "1,234,567")`
- [SHOW] The created issue (`gh issue view <n>` or the browser): title,
  acceptance criteria, `p3` label.
- [SAY] "Notice the acceptance criteria are concrete and testable — *that's*
  what lets the background agent finish without me. The plan caps the quality
  of the result."
- [SHOW] The card on the board, sitting in **Backlog** — "parked. Nothing is
  building. I decided *what*, not *go*."
- [SAY] Tease: "One ticket is easy. But real features interleave — that's an
  epic, next video."
- [SAY] Landing line: **"Planning is the foreground work that makes background
  work trustworthy."**

---

## Video 3 — Turn it into an epic (≈5–6 min)

**Goal:** decompose interleaving work into an epic + children on an integration
branch.

- [SAY] "When pieces depend on each other, you don't want each landing on `main`
  half-wired. That's an epic."
- [SHOW] `/epic plan human-readable count + percentage formatters for
  crates/util, plus a combined ratio summary that composes both`
- [SAY] Narrate the decomposition as it appears: a parent epic, ~3 children,
  and crucially a **`Depends on:`** link on the child that composes the others.
- [SHOW] The parent issue's children checklist; the child issues' labels
  (`feature`) and dependency lines.
- [SHOW] `git ls-remote --heads origin 'epic/*'` → the integration branch exists.
- [SAY] "`plan` stops here on purpose — it cut the branch but built nothing.
  Planning and running are separate steps."
- [SAY] Quick contrast: independent work that lands cleanly on `main` → `/sprint`;
  interleaving work → `/epic`. "Don't pay the integration-branch tax for a flat
  list."
- [SAY] Landing line: **"An epic is a plan with a place to assemble — children
  stack on one branch, reviewed as the steps they actually are."**

---

## Video 4 — Run the epic autonomously (≈6–8 min) — *the payoff*

**Goal:** work gets built in the background while you watch the board.

- [SAY] "Here's the agentic headline: I give the go signal and go do something
  else."
- [SHOW] Path B (board-driven): `/ticket move <epic#> todo`, then
  `DISPATCH_PERMS=acceptEdits /loop 5m /dispatch`.
  - [SAY] "Move to Todo = go. The dispatcher reconciles the board and launches a
    headless implementer. `DISPATCH_PERMS` is how I opt into hands-off — unset,
    it's a safe dry-run."
  - [SAY] (Mention Path A as the simpler alt: `/epic run <epic#>` if you'd rather
    drive it directly.)
- [SHOW] Split-screen the board while it works. Narrate the transitions as they
  happen: children **In Progress → In Review** (PRs open) **→ Done**; the
  independent two go first; the dependent one flips from held to building once
  its deps close.
- [SHOW] `/inspect` for a live read of what's running and how far along —
  "this is how I check in *without* blocking myself."
- [WATCH] Real epics take several minutes per child. Plan to **time-lapse /
  cut** the dead air; narrate over the board updating. Have a pre-baked board in
  a second tab as a fallback if a live run stalls.
- [SHOW] `git log --oneline origin/main..origin/epic/<n>-<slug>` → one commit per
  child; `gh pr list --base main` → empty.
- [SAY] Landing line: **"It built itself, in dependency order, on its own branch
  — and `main` hasn't moved. The board told the whole story."**

---

## Video 5 — Close the epic (≈5–6 min)

**Goal:** the judgement step — combined review, then ship as one PR.

- [SAY] "The agent built it. Shipping it is still my call — with a review gate
  watching my back."
- [SHOW] `/epic finish <epic#>`.
- [SAY] "Finish runs a review gate *first*, and it's a hard gate. Three fresh
  reviewers read the *combined* diff — simplification, cross-PR correctness,
  dead code — things no single child PR could see."
- [WATCH] Great moment if the gate finds something real (in our own run it
  caught a rounding bug). If it does, show the **fix-now** path: it patches the
  branch, re-reviews to clean, *then* opens the PR. If your run comes back
  clean, say so and show the choice menu anyway.
- [SHOW] The single squash PR to `main` (`feat(#n): …`, `Closes #n`); the epic
  card moves to **In Review**. "One PR. This is the thing I actually eyeball."
- [SHOW] `gh pr view <pr#> --web`, then `gh pr merge <pr#> --squash`.
- [SHOW] Board flips the epic to **Done**; children closed. `/epic cleanup`.
- [SAY] Recap the loop over the board: planned (foreground) → built
  (background) → shipped (foreground). "`main` got one clean, reviewed commit
  for the whole feature."
- [SAY] Series landing line: **"That's working agentically. You keep the
  judgement; the agents take the grind; the board keeps everyone honest."**

---

## Production notes

- **Determinism:** the AI may name functions or split children differently each
  run. Narrate the *board transitions* and the *shape* (independent first,
  dependent held-then-built), which are stable — not exact identifiers.
- **Pacing:** Videos 1–3 are calm and explanatory; Video 4 is where you lean on
  time-lapse; Video 5 is the satisfying close. Total series ≈ 30 min.
- **Fallbacks:** keep a finished board + a merged example in spare tabs so a
  stalled live run never dead-ends a recording.
- **Lower-third callouts** worth supering: "Todo = go", "main hasn't moved",
  "review gate caught this", "you own the merge".
