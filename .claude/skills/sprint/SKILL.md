---
name: sprint
description: "Plan or run a sprint of independent tickets. 'plan <feature>' decomposes a feature into independent GitHub issues (no integration branch — each lands on the default branch on its own). Pass issue numbers to execute them in phased dependency order. With no args, previews the sprint-ready queue. Triggers on: 'sprint', 'plan sprint', 'break this into tickets', 'run tickets', 'execute tickets', 'start sprint'."
argument-hint: "[plan <FEATURE-DESCRIPTION>] | [plan] | [issue-numbers] | (no args = preview queue)"
allowed-tools: [Bash, Read, Write, Edit]
---

# Sprint Orchestrator

A sprint is a batch of *independent* tickets that each land on the
default branch on their own. Use this when the work decomposes into
pieces that don't interleave — no shared runtime contract across
siblings, no half-migrated state if you ship one without the others. If
children DO interleave, use `/epic plan` instead — same decomposition
step, plus an integration branch. See `.claude/WORKFLOW.md`.

## Arguments

The user invoked this with: `$ARGUMENTS`.

## If the user said `plan <FEATURE-DESCRIPTION>` — decompose a feature

Create independent GitHub issues, no parent epic, no integration branch.
Each can later be picked up by `/implement <N>` and lands on the default
branch directly.

1. **Read context.** `specs/prd.md` for product context; `AGENTS.md` for
   stack. Explore the codebase to see what already exists. Check existing
   issues to avoid duplicates: `gh issue list --state all --limit 100`.
2. **Sanity-check it's sprint-shaped (independent), not epic-shaped
   (interleaved).** If at least one child's runtime contract genuinely
   depends on another being partially complete (the middle state would
   break the default branch), stop and tell the user to run `/epic plan`
   instead. Don't add integration-branch overhead for nothing.
3. **Break the feature into 3–8 discrete tickets,** ordered by
   dependency. Consider spawning the `architect` agent to do the
   decomposition if the feature is non-trivial.
4. **Create each issue** via `gh issue create`:
   ```bash
   gh issue create --title "<short, action-oriented>" \
     --label sprint --label p3 --body "$(cat <<'EOF'
   ## Goal
   <one paragraph>
   ## Acceptance criteria
   - [ ] <concrete, testable>
   ## Files to touch
   - <path>
   ## Implementation steps
   1. ...
   ## Depends on
   #<n>   (omit the line if none)
   EOF
   )"
   ```
   Put a real `Depends on: #N` line on every ticket that has a hard
   dependency — that's what the phaser below reads.
5. **Show a summary table** of what was created:

   | # | Title | Priority | Depends on |
   |---|-------|----------|------------|

6. **Hand off.** End with: *"Pick a ticket and run `/implement <N>`, or
   `/sprint <N1> <N2> …` to batch-execute them in phased dependency
   order. To watch agents run in parallel, fire `/implement <N>` on
   several independent tickets at once."* Don't auto-run — the user picks
   the entry point.

## If the user said `plan` (just the word) or passed no arguments

Preview mode. Nothing launches.

1. `gh issue list --label sprint --state open --json number,title,labels,body`.
2. Parse `Depends on:` lines to build a dependency graph and group into
   phases (phase 1 = no open dependencies; phase k = deps all in earlier
   phases).
3. Show the user the phase grouping and which tickets are ready now.
4. Ask whether to launch (and which tickets), or wait.

## If the user specified issue numbers (e.g. `12 13 14`)

1. Fetch each: `gh issue view <n> --json number,title,body,labels`.
2. **Phase them** by dependency (parse `Depends on:`):
   - Phase 1: tickets whose deps are none / already closed.
   - Later phases: tickets depending on earlier-phase tickets.
3. Show the proposed phases and confirm with the user.
4. Mark each in-progress as it starts (`gh issue edit <n> --add-label
   in-progress --add-assignee @me`).
5. **Execute a phase:** for each ticket in the phase, run `/implement
   <n>`. Tickets within a phase are independent — they can run in
   **parallel** (each `/implement` uses its own worktree; whichever PR
   lands second rebases on the updated default branch). This parallel
   fan-out is the demo.
6. Advance to the next phase only after every ticket in the prior phase
   has its PR merged and its issue closed.
7. When all phases are merged, suggest `/epic review`-style cleanup is
   not needed (sprints land independently), but a quick `gh pr list
   --state merged` recap is nice. Done.

## Notes

- `/implement` never auto-merges to the default branch — it opens PRs and
  runs the review gate. The human merges sprint PRs (or you do, once the
  gate is `clean`, if the user authorized it).
