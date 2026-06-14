---
name: epic
description: "Plan and run a multi-ticket epic: decompose a feature into a parent epic issue + child issues and stack PRs on a shared integration branch instead of landing each child on the default branch. Use when children interleave (one child's runtime contract depends on another's incomplete state) — stacking on an integration branch keeps each child PR reviewable without breaking the default branch. Triggers on: 'epic', 'plan epic', 'break this into an epic', 'start epic', 'integration branch', 'stack PRs', 'finish epic'."
argument-hint: "status | plan <FEATURE> | start <EPIC-#> | next | run | review [<EPIC-#>] | finish [<EPIC-#>] [--merge] | cleanup"
allowed-tools: [Bash, Read, Write, Edit, Agent]
---

# Epic — integration-branch workflow

For multi-ticket arcs where landing each child directly on the default
branch would temporarily break the runtime contract, stack child PRs on a
shared **integration branch** and squash that branch into the default
branch as one PR at the end. See `.claude/WORKFLOW.md` for the issue
model, branch names, and review gate.

## Why this exists (vs. landing on the default branch directly)

If every child PR has to compile and pass tests against the default
branch, you ship inert scaffolding ahead of its consumer (PR A lands a
module nothing imports; PR B wires it; PR C deletes what it replaced).
Fine for two PRs, taxing for a 5–7 PR arc. An integration branch lets
each child PR be reviewed *as the step it actually is*, with one squashed
delivery at the end.

## Intent banner

Every invocation prints one line first: mode, what branch PRs target,
what it won't do.

```
epic: <subcommand> — <action>. PRs target <branch>. Will not <thing>.
```

## Subcommands (`$ARGUMENTS`)

- `status` (default) — report only, never spawns work.
- `plan <FEATURE>` — decompose into a parent epic issue + child issues,
  then chain into `start`.
- `start <EPIC-#>` — cut the integration branch, label/link children.
- `next` — implement the next unblocked child, merge into integration if
  the review gate was clean. One child.
- `run` — loop `next` until no unblocked child remains.
- `review [<EPIC-#>]` — multi-agent fresh-context review of the
  integration branch vs the default branch.
- `finish [<EPIC-#>] [--merge]` — open the squash-to-default PR (gated on
  `review`).
- `cleanup` — remove merged integration-branch worktrees.

**Epic inference** (when `<EPIC-#>` is omitted for next/run/finish/
cleanup): find open issues labeled `epic`. If exactly one has an active
`epic/<#>-*` branch on origin, use it. If zero or multiple, ask.

## `status` (default)

For each open epic issue (`gh issue list --label epic`):
- Its integration branch and commits ahead of the default branch
  (`git rev-list --count origin/main..origin/epic/<#>-*`).
- Open child PRs (`gh pr list --base epic/<#>-*`) and their review-gate
  state (read the `review gate:` PR comment).
- Each child issue's status (open/in-progress/closed).
- Leftover worktrees of merged/closed children (suggest `cleanup`).
- A one-line recommendation: implement next child / ready for `next` /
  ready for `finish`.

Do not modify anything.

## `plan <FEATURE>`

Decompose into a parent epic + 3–8 children, then chain into `start`.

1. **Read context:** `specs/prd.md`, `AGENTS.md`, explore the codebase
   (`crates/`). Check existing issues to avoid duplicates
   (`gh issue list --state all --limit 100`). Consider spawning
   **architect** to design the breakdown.
2. **Sanity-check it's epic-shaped.** Children must interleave — at least
   one child's runtime contract depends on another being partially built.
   If they're independent or strictly sequential and each lands on the
   default branch cleanly, stop and tell the user to run `/sprint plan`.
   Don't add integration-branch overhead for a flat list.
3. **Create the parent epic issue:**
   ```bash
   gh issue create --title "<epic title>" --label epic --label p2 \
     --body "$(cat <<'EOF'
   ## Overview
   <what the epic delivers>
   ## Why this is an epic
   <the interleave reason — which child depends on another's partial state>
   ## Children
   - [ ] (filled in after children are created)
   EOF
   )"
   ```
4. **Create each child issue** labeled `feature`, body with Overview,
   Acceptance criteria, `Part of #<epic>`, and **`Depends on: #<n>`** for
   every real dependency (not optional — `next` reads this to pick the
   next unblocked child; without it the pick falls back to issue-number
   order and gets interleaved epics wrong).
5. **Link each child as a native GitHub sub-issue of the parent.** This is
   what makes the Project board slice/group by parent and render the
   parent's progress bar. After creating a child:
   ```bash
   CID=$(gh api repos/<owner>/<repo>/issues/<child> --jq '.id')   # integer id
   gh api --method POST repos/<owner>/<repo>/issues/<epic>/sub_issues \
     -F sub_issue_id=$CID
   ```
   The `Part of #<epic>` body line stays as the human-readable backup; the
   sub-issue link is the structured one the board uses.
6. **Update the parent's checklist** to reference the children:
   `gh issue edit <epic> --body` with `- [ ] #<child> title` lines.
7. **Show a summary table:**

   | # | Title | Priority | Depends on |
   |---|-------|----------|------------|

8. **Chain into `start <epic>`.** Don't stop and ask — `plan` is
   plan-and-start. Banner: *"epic: plan — finished decomposition, cutting
   integration branch for #<epic>. Will not start running children."*
9. **Stop after `start`.** Report the integration branch, the children,
   and the next step (`/epic next` for one, `/epic run` for the loop).
   Don't auto-run.

### Sizing
Each child small enough for one agent session (1–3 files). Acceptance
criteria concrete and testable. Foundational work first. Don't create
children for things that already exist.

## `start <EPIC-#>`

Pre-flight: `git fetch origin`; confirm the epic issue exists and has at
least one child (`feature` issue with `Part of #<epic>`).

1. **Integration branch name:** `epic/<epic>-<slug>` from the epic title.
2. **Cut it from the default branch without a local checkout** (push the
   remote ref directly — non-destructive):
   ```bash
   git fetch origin
   git push origin origin/main:refs/heads/epic/<epic>-<slug>
   ```
   If it already exists, leave it (don't overwrite in-flight work).
3. **Record the integration branch** so other invocations find it: write
   `.claude/epics/epic-<epic>.md` with the branch name, the child list,
   and the rule "every child PR's `--base` is this branch." (This file is
   the portable equivalent of a project-memory note; commit it on the
   first child PR or leave it untracked — it's local coordination state.)
4. **Update each child issue** to name the branch: append a line *"Target
   branch: `epic/<epic>-<slug>` (not the default branch)."* via
   `gh issue edit`.
5. **Move the epic card to In Progress** (the skill owns this):
   `.claude/scripts/set-status.sh <epic> "In Progress"`. The children's
   statuses are owned by `/implement` (which `/epic next` calls) — it sets
   each child In Progress on start and In Review when its PR opens — so the
   board tracks the epic's progress child by child. `Done` comes from the
   GitHub "Item closed → Done" workflow when `next` closes a merged child.
6. **Report:** integration branch, children, next step (`/epic next` or
   `/epic run`).

## `next`

Single-child execution.

1. Resolve the active epic + integration branch (`.claude/epics/*` or the
   single open `epic` issue). Banner.
2. **Pick the next unblocked child:** lowest-numbered open `feature`
   child of the epic whose `Depends on:` issues are all closed (== merged
   into integration). State the pick and reasoning in the banner.
3. **Fast-forward the integration branch over the previous child's tip**
   if there was one (auto-closes the previous child PR as merged):
   ```bash
   git fetch origin
   git push origin origin/feat/<prev-child-slug>:refs/heads/epic/<epic>-<slug>
   ```
   Safe to re-run.
4. **Run `/implement <child>`.** It creates the worktree, codes test-
   first, opens the child PR against the integration branch, runs the
   review gate, and returns an outcome string.
5. **Merge gate** on the returned outcome:
   - `clean` → merge the child PR into integration and close the child
     issue:
     ```bash
     gh pr merge <pr> --rebase --delete-branch
     gh issue close <child> --comment "Merged into epic/<epic>-<slug>."
     ```
     Tick the parent checklist (`gh issue edit <epic>`).
   - `actionable` / `failed` → stop. Surface the gate summary, PR URL,
     and recommended fix. Wait for the user.

Don't proceed to the next child automatically — `next` is one child. Use
`run` for the loop.

## `run`

Loop `next` until no unblocked child remains.

```
while an unblocked open child exists:
  /epic next
  if it returned without merging (gate not clean) → stop, hand back
  else → continue
```

When the queue is empty, report "epic ready for `/epic finish`."

## `review [<EPIC-#>]`

Run after the last child merged into integration, before `finish`.
Per-PR review saw each child in isolation; this sees the *combined* shape
and the *simplification* opportunities only visible once everything's in.
Fresh-context subagents get only the squashed diff and child-PR titles —
they can't inherit the implementer's remembered justifications.

1. Resolve the integration branch. `git fetch origin`.
2. **Ensure an integration worktree exists.** Reuse a merged child's
   worktree if present (fast-forward it to the integration tip); else
   create one:
   ```bash
   git worktree add -B epic/<epic>-<slug> \
     .claude/worktrees/epic-<epic> origin/epic/<epic>-<slug>
   ```
   Record its path as `$WT`.
3. **Fan out three subagents in parallel** (one message, three `Agent`
   calls). Each `cd`s into `$WT` where the integration tip is checked
   out, and gets `git diff origin/main...HEAD` plus
   `gh pr list --base epic/<epic>-<slug> --state merged`:

   - **Lens 1 — Simplification (`architect`):** find abstractions to
     collapse, helpers one PR made redundant for another, config knobs
     nobody sets, code paths the combined diff made dead, types that
     exist for one caller. Concrete deletions with file:line, highest-
     impact first. Skip correctness.
   - **Lens 2 — Cross-PR correctness (`reviewer`):** read
     `.claude/review-patterns.md`, walk every pattern against the
     *combined* diff. Focus on interactions only visible at the merged
     shape (PR-A's helper vs PR-D's stale caller; PR-B deleted a knob
     PR-F still reads). P0/P1/P2 with file:line + pattern#.
   - **Lens 3 — Dead code & stale refs (`reviewer`):** for every symbol
     the diff added, is it called anywhere? For every symbol removed,
     grep the tree for residual refs (source, build manifests, CI,
     scripts, docs). Report dead-additions and stale-references.

4. **Consolidate.** Dedupe across lenses. One P0/P1/P2 list with counts:
   `simplification: N, correctness: N P0/P1, dead-code: N`.
5. **Triage:**
   - 0 items → report `clean — ready for /epic finish`, stop.
   - Findings → ask the user (`AskUserQuestion`): apply now / skip &
     finish anyway (downgrade to follow-up issues) / pause for manual
     review.
   - On *apply now*: spawn **coder** in `$WT` with the findings; loop
     with Lens-2 reviewer until clean; commit and
     `git push origin epic/<epic>-<slug>` from `$WT`. Re-run `review`
     once to confirm convergence.
6. **Outcome string** (for `finish`): `clean` / `applied` / `paused`.

## `finish [<EPIC-#>] [--merge]`

Squashes the integration branch into one PR to the default branch.
**Default: open the PR and stop** — this is the one PR you eyeball.

**`review` is a hard gate.** `finish` always runs `review` first; the
squash PR opens only on `clean`/`applied`. On `paused`, `finish` stops.

1. **Run `review` (gate).** Branch on its outcome (`clean`/`applied` →
   proceed; `paused` → stop and print pending findings).
2. **Refresh.** `git fetch origin`. List what will squash
   (`git log origin/main..origin/epic/<epic>-<slug> --oneline`). If the
   default branch moved, rebase the integration branch onto it:
   ```bash
   git checkout -b epic-<epic>-rebase origin/epic/<epic>-<slug>
   git rebase origin/main
   git push --force-with-lease origin epic-<epic>-rebase:epic/<epic>-<slug>
   ```
3. **Open the final PR** to the default branch:
   ```bash
   gh pr create --base main --head epic/<epic>-<slug> \
     --title "feat(#<epic>): <epic title>" \
     --body "Squash of the #<epic> integration branch.

   Children: <#a, #b, …>

   Closes #<epic>
   $(for c in <children>; do echo "Closes #$c"; done)

   ## Test plan
   <commands + result>"
   ```
   The `Closes` lines close the epic and any still-open children when
   this merges to the default branch.
4. **Move the epic card to In Review** (the skill owns this transition,
   mirroring how `/implement` flips a ticket to In Review when its PR
   opens): `.claude/scripts/set-status.sh <epic> "In Review"`. It returns
   to **Done** automatically when the squash PR merges and closes #<epic>
   (the GitHub "Item closed → Done" workflow).
5. **With `--merge`:** set auto-merge squash:
   `gh pr merge <pr> --squash --auto --delete-branch`. Otherwise stop and
   hand the PR URL to the user.
6. Suggest `/epic cleanup` once merged.

## `cleanup`

`git worktree list` → remove worktrees whose branch is merged into the
default branch or deleted on origin (`git worktree remove <path>`).
`git fetch --prune`. Report what was removed.
