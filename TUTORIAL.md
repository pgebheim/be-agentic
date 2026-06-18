# Tutorial: working agentically

A hands-on walkthrough of the multi-agent workflow in this repo. It's the
written companion to the video series — clone the repo, run
[`.claude/setup.sh`](README.md#try-the-workflow-yourself-clone-and-follow-along),
and follow along in your own GitHub.

By the end you'll have planned a piece of work, turned it into an **epic**,
watched it get built **autonomously** while you did something else, and
**closed** it through a review gate into one clean PR.

> **Want Claude to walk you through this live instead of reading?** Run
> `claude` and type **`/tutorial`**. It detects where you are from your real
> board/branch state, teaches one segment at a time, has you run the actual
> commands, and verifies each checkpoint before advancing (it can even run
> setup for you). This document is the written version of that same flow.

---

## The mental model: foreground vs. background

Being "agentic" isn't about handing everything to the robot. It's about
**putting the right work in the right place**:

| You stay in the **foreground** for… | You push to the **background**… |
|---|---|
| Deciding *what* to build (planning) | The actual implementation grind |
| Reviewing and merging (judgement) | Test-first coding, PR creation |
| Steering when something's off | Long multi-step arcs (whole epics) |
| Small, fast edits you'd rather just do | Anything that runs for 10+ minutes |

The **GitHub Project board is the control surface.** Columns mean exactly one
thing each:

```
Backlog  →  Todo  →  In Progress  →  In Review  →  Done
 parked     "go"      being built     PR open      merged
```

Moving a card to **Todo** is your "go" signal. Everything else (In Progress,
In Review, Done) is set *by the agents and by GitHub* as work actually
happens — the board always reflects reality, not intentions.

The skills you'll use:

| Skill | What it does | Foreground / background |
|---|---|---|
| `/spec` | Define/refine what the project is | foreground |
| `/ticket` | Create & move issues on the board | foreground |
| `/sprint` | Plan/run a set of independent tickets | both |
| `/epic` | Plan, run, and close a multi-ticket arc on an integration branch | both |
| `/implement` | Build one ticket end-to-end (TDD → PR → review gate) | background |
| `/dispatch` | Watch the board; auto-launch implementers for Todo cards | background |
| `/inspect` | Read-only: what's running and how far along | foreground |

> **The example we'll build.** A small, dependency-free feature in
> `crates/util`: human-readable **count** and **percentage** formatters, plus a
> combined **ratio summary** that uses both. It's deliberately tiny so the
> *workflow* is the star — and it only touches `crates/util`, which has no
> blockchain dependencies, so `cargo test -p be-util` is fast. Your AI may name
> the functions slightly differently; that's fine — watch the **board
> transitions**, which are what this tutorial is really about.

---

## Segment 0 — Setup (once)

Covered in the [README quickstart](README.md#try-the-workflow-yourself-clone-and-follow-along).
The short version:

```bash
.claude/setup.sh --check     # verify gh ≥ 2.20, auth, and the repo/project scopes
.claude/setup.sh             # create your board + columns + labels + .claude/config.sh
```

Then do the two clicks `setup.sh` prints (Project → ⋯ → Workflows): enable
**Auto-add to project** (so new issues appear on the board) and, optionally,
**Item closed → Done**.

**Checkpoint:** open your board URL. You should see five empty columns:
Backlog, Todo, In Progress, In Review, Done.

---

## Segment 1 — The idea of being agentic

*Goal: internalize the foreground/background split before touching a skill.*

Nothing to run yet — this is the framing. Talking points:

- An agent that codes for 20 minutes shouldn't hold your terminal hostage.
  Send it to the **background** and get on with planning the next thing.
- You stay in charge of the two decisions that matter: **what** gets built
  (you move the card to Todo) and **whether it ships** (you merge the PR).
- The board is how you and the agents stay in sync without watching each
  other. Glance at it anytime; run `/inspect` for a live read.

**Checkpoint:** you can say which column is the "go" signal (Todo) and which
two moments are yours to own (planning, merging).

---

## Segment 2 — Plan a ticket

*Goal: turn an idea into a well-formed issue on the board.*

Ask the ticket skill to create one:

```
/ticket create Add a format_count helper to crates/util that renders a u64
with thousands separators (1234567 -> "1,234,567")
```

`/ticket` writes a GitHub issue with a clear title, an acceptance-criteria
body, and a priority label (`p3` by default). For a bigger piece of work you'd
reach for `/sprint plan <feature>` (independent tickets) or `/epic plan`
(interleaving work — next segment).

**What you'll see**

- A new issue in your repo (`gh issue view <n>`).
- A card for it on the board. New cards land in **Backlog** (or **Todo** if you
  said so) — *parked until you choose to start it*.

**Checkpoint:** `gh issue list` shows your ticket; it's on the board. You did
the *what*; nothing is building yet.

> **Why "plan" matters.** The quality of autonomous work is capped by the
> quality of the ticket. Concrete, testable acceptance criteria are what let
> the background agent finish without you. Skim the issue before moving on.

---

## Segment 3 — Turn it into an epic

*Goal: decompose interleaving work into a parent epic + children on a shared
integration branch.*

Some work is one ticket. But when pieces **depend on each other** — e.g. a
"ratio summary" that composes a count formatter and a percent formatter — you
don't want each landing on `main` half-wired. That's an **epic**: child PRs
stack on one integration branch and squash to `main` as a single change.

```
/epic plan human-readable count + percentage formatters for crates/util,
plus a combined ratio summary that composes both
```

`/epic plan` will:

1. Decompose into a **parent epic** issue + 3-ish **child** issues
   (e.g. `format_count`, `format_percent`, and a `format_ratio_summary` that
   **depends on** the first two).
2. Link the children as native sub-issues (the board shows the parent's
   progress bar).
3. **Cut the integration branch** `epic/<n>-<slug>` and stop — it does *not*
   start building (that's the next segment).

**What you'll see**

- A parent issue labeled `epic` with a checklist of children.
- Child issues labeled `feature`, each with `Depends on: #…` where real.
- A new branch on origin: `epic/<n>-<slug>`.
- On the board: the epic + children as cards (still parked).

**Checkpoint:** `gh issue view <epic#>` shows the children checklist;
`git ls-remote --heads origin 'epic/*'` shows the integration branch. You have
a plan, not yet a build.

> **Ticket vs. epic, quickly:** independent things that each land cleanly on
> `main` → `/sprint`. Things that interleave (one needs another half-built) →
> `/epic`. Don't pay the integration-branch tax for a flat list.

---

## Segment 4 — Run the epic autonomously

*Goal: the payoff — work gets built while you watch the board instead of
typing.*

There are two ways to kick it off. Both run the **same** skills; one you drive,
one the board drives.

### 4a. Drive it yourself (foreground, watch it go)

```
/epic run <epic#>
```

`/epic run` loops over the children in dependency order: for each unblocked
child it runs `/implement` (which works in its own git worktree, codes
test-first, opens a child PR against the integration branch, and runs the local
review gate), merges clean children into the integration branch, and moves on.
The dependent child (the ratio summary) is held until its deps close, then
picked up automatically.

### 4b. Let the board drive it (background, hands-off)

This is the "agentic" headline: move the card to **Todo** and let the
dispatcher grab it.

```
/ticket move <epic#> todo          # the "go" signal
DISPATCH_PERMS=acceptEdits /loop 5m /dispatch
```

Each tick, `/dispatch` reconciles the board from truth and launches a headless
implementer for any ready Todo card (an epic → `start` + `run`), up to a
concurrency cap. It **stops before** `/epic finish` — squashing to `main` stays
yours. With `DISPATCH_PERMS` unset it's a safe dry-run; set it to opt into
autonomous launching. (Advanced: there's also a one-shot supervised
`dispatch-drain` workflow — see `.claude/skills/dispatch/SKILL.md`.)

### Watch it happen — *without* blocking yourself

This is the foreground/background split in action. While it builds:

```
/inspect                 # what's running, how far each has gotten
# or just refresh the board, or:
gh pr list --base 'epic/*'
```

**What you'll see** (the deterministic part):

- Children move **Todo/Backlog → In Progress → In Review** (PR opens) → **Done**
  (merged into the integration branch, issue closed).
- The two independent children build first (concurrently, if the cap allows);
  the dependent one flips from held to In Progress once its deps are Done.
- The epic card sits at **In Progress** while its children churn.
- The integration branch grows one commit per merged child.

**Checkpoint:** all children **Done/closed**; `git log --oneline
origin/main..origin/epic/<n>-<slug>` shows one commit per child; **no PR
targets `main` yet**. The epic ran itself; `main` is untouched.

---

## Segment 5 — Close the epic

*Goal: the judgement step — review the combined change and ship it as one PR.*

```
/epic finish <epic#>
```

`finish` runs a **review gate first** (it's a hard gate). Three fresh-context
reviewers look at the *combined* diff — simplification, cross-PR correctness,
dead code — things no single child PR could see in isolation. Only on a clean
(or applied-fixes) result does it open the squash PR.

> In our own dry run of this exact flow, the gate caught a real rounding bug a
> per-child review had missed. That's the point of the combined review — and
> why closing stays in *your* foreground.

If the gate finds something, you'll be asked: **fix now**, **finish anyway**
(file follow-ups), or **pause**. On clean/applied it opens **one PR** to `main`
(`feat(#<n>): …`, with `Closes #<n>`) and moves the epic card to **In Review**.
It does **not** merge — that one PR is the thing you eyeball.

**Ship it:**

```
gh pr view <pr#> --web      # read the squashed diff
gh pr merge <pr#> --squash  # when you're happy
```

Merging closes the epic; GitHub (or the dispatcher's reconcile) flips the card
to **Done**. Then tidy up:

```
/epic cleanup               # remove merged integration-branch worktrees
```

**Checkpoint:** the epic card is **Done**, the children are closed, and `main`
has exactly one squashed commit for the whole feature — reviewed as a unit,
shipped on your say-so.

---

## You just worked agentically

- **Planned** in the foreground (Segments 2–3) — you owned the *what*.
- **Built** in the background (Segment 4) — the agents owned the grind while
  you watched the board.
- **Shipped** in the foreground (Segment 5) — you owned the *merge*, with a
  review gate watching your back.

That's the loop. Scale it up: more cards in Todo, a higher dispatch cap, longer
epics — the board stays your single source of truth and your control surface.

---

## Appendix — troubleshooting

| Symptom | Fix |
|---|---|
| New issues don't appear on the board | Enable the Project's **Auto-add** workflow (Project → ⋯ → Workflows → Auto-add to project → your repo). |
| Closed issues don't move to **Done** | Enable **Item closed → Done** (same Workflows menu). The dispatcher's reconcile also catches this on its next tick. |
| `setup.sh` says a scope is missing | `gh auth refresh -s project,read:project,repo` then re-run. |
| `/dispatch` launches nothing | `DISPATCH_PERMS` is unset (safe default). Set `DISPATCH_PERMS=acceptEdits` (or `bypassPermissions`) to allow autonomous launching. |
| Board points at the wrong project | Check `.claude/config.sh` (written by `setup.sh`); or export `DISPATCH_PROJECT=<n>` to override. |
| Tests fail in the background agent | Confirm your toolchain is installed (this repo: `cargo`). The four project commands live in `AGENTS.md`. |

**Reset to try again:** close any open issues/PRs, delete the integration
branch (`git push origin --delete epic/<n>-<slug>`), and move the cards back to
Backlog. Your board and `.claude/config.sh` stay as they are.
