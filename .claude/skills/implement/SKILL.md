---
name: implement
description: "Implement a GitHub issue end-to-end: spec review, TDD (red→green), pre-PR self-review, open a PR, run the local review gate, then hand back. Never auto-merges to the default branch. Triggers on: 'implement', 'implement ticket', 'work on', 'pick up', 'start #'."
argument-hint: "[<issue-number>] — e.g. '12'. Optional: infers from current feat/<n>-* branch or single active epic integration branch."
allowed-tools: [Bash, Read, Write, Edit, Agent]
---

# Implement Issue

Pick up a GitHub issue, code it test-first, open a PR, run the local
review gate, and hand back. **Never auto-merges to the default branch.**
See `.claude/WORKFLOW.md` for branch/PR/review conventions and `AGENTS.md`
for the four project commands.

## Arguments

`$ARGUMENTS` is optionally an issue number (e.g. `12`).

**Inference (when omitted):**
1. If the current branch matches `feat/<n>-*` or `fix/<n>-*`, use `#<n>`.
2. Else if exactly one epic integration branch is active (one
   `epic/*` branch on origin, or one open issue labeled `epic`), pick its
   lowest-numbered open child (`feature` issue with `Part of #<epic>`)
   whose `Depends on:` are all closed.
3. Otherwise, ask.

Print the resolved issue and inference path as the first line, e.g.
`implement: #12 (inferred from branch feat/12-block-codec)`.

## Step 1 — Load issue and set up a worktree

1. Fetch the issue: `gh issue view <n> --json number,title,body,labels`.
   The body is the spec.
2. Mark it in progress — **both** the label and the board Status (this skill
   owns the status transition; don't skip it even for a "trivial" ticket):
   ```bash
   gh issue edit <n> --add-label in-progress --add-assignee @me
   .claude/scripts/set-status.sh <n> "In Progress"
   ```
3. **Determine the base branch** (per WORKFLOW.md):
   - If this issue is a child of an epic with an active integration
     branch (`epic/<parent>-*`), base is that integration branch.
   - Otherwise base is the default branch (`origin/main`).
4. **Create an isolated worktree** off the base. Always fetch first — a
   stale base silently puts you on a pre-merge tip.
   ```bash
   git fetch origin
   slug=<n>-<kebab-title>
   git worktree add -b feat/$slug .claude/worktrees/$slug origin/<base>
   cd .claude/worktrees/$slug
   ```
   Copy any gitignored local config the build needs into the worktree if
   applicable (env files, etc.). For this Rust repo, `cargo` works from a
   fresh checkout with no extra setup.
5. Read the issue body carefully — it's the spec for the whole change.

## Step 2 — Spec review (parallel: architect + qa)

Launch both agents in one message (two `Agent` calls):

- **architect**: "Review this issue for implementability. Identify
  ambiguities, missing acceptance criteria, the files that need to
  change, and a suggested implementation order. Worktree: {path}.
  Issue #<n>: {title}\n\n{body}"
- **qa**: "Review this issue from a testing perspective. What test cases
  are needed? Are the acceptance criteria testable? What edge cases?
  Worktree: {path}. Issue #<n>: {title}\n\n{body}"

Read both. If either surfaces something that should be fixed before
coding, update the issue body (`gh issue edit`) and tell the user what
changed and why.

## Step 3 — RED: tests first

Launch **qa** to write failing tests against the spec, before any
implementation:

- **qa**: "Write tests for issue #<n>. Cover every acceptance criterion
  plus the edge cases the architect flagged. They must compile and fail
  for the right reason (missing implementation), not a syntax error.
  Worktree: {path}. Conventions per AGENTS.md.\n\nIssue: {title}\n{body}
  \n\nArchitect notes:\n{architect_output}"

Run the test command from `AGENTS.md` in the worktree. **Verify red:**
the new tests must fail because the behavior is missing, not because of a
typo. A test that passes immediately was pinning existing behavior — send
it back. A syntax error is a qa bug — fix before moving on.

## Step 4 — GREEN: minimum implementation

Launch **coder** with the failing tests as the spec:

- **coder**: "Implement issue #<n> to make the failing tests pass.
  Worktree: {path}. Minimum change — no features no test requires.
  Conventions per AGENTS.md.\n\nIssue: {title}\n{body}\n\nArchitect
  notes:\n{architect_output}\n\nFailing tests:\n{test_output}"

Re-run tests. Still red → send coder a fix iteration with the failures.
Max 3 iterations; if still red, stop and surface to the user — the spec
is wrong or a constraint was missed. If implementing exposes a missing
edge case, add the test first (back to RED) before piling on behavior.

## Step 4.25 — REFACTOR (optional, only while green)

If the GREEN code has obvious duplication or awkward naming, spawn coder
once more, told "no new behavior, tests stay green." Re-run. Skip if
already clean.

## Step 4.5 — Pre-PR self-review (gate before push)

The point: catch findings locally so the post-PR review gate has nothing
to say. Spawn the **reviewer** agent:

- **reviewer**: "Review `git diff origin/<base>...HEAD` for issue #<n>.
  Read `.claude/review-patterns.md` first and walk every pattern. Run the
  lint and test commands from AGENTS.md. Worktree: {path}. File:line refs
  for every finding, tagged with the pattern number. If clean against
  every pattern and the commands pass, say so."

Classify:
- **No P0/P1 and commands pass** → proceed to Step 5. (P2/P3 are fine to
  ship; surface them in the final report.)
- **Any P0/P1, or failing command** → hand to **coder** to address:
  "Address these pre-PR findings on #<n>. Worktree: {path}. For each:
  apply the fix or reply one line why it's wrong. Don't silently skip.
  Findings:\n{reviewer_output}". Then re-spawn reviewer (fresh context).
  Loop until no P0/P1 — max 2 iterations. Still failing after 2 → stop,
  surface to user, don't push.

Report the gate state before pushing, e.g. `tests: green, review: 0
P0/P1 + 2 P2 (deferred)`.

## Step 5 — Push and open the PR

1. Stage and commit with a message referencing the issue:
   `git commit -m "feat(#<n>): <summary>"`.
2. Push: `git push -u origin feat/$slug`.
3. Open the PR (per WORKFLOW.md):
   ```bash
   gh pr create --base <base> \
     --title "feat(#<n>): <issue title>" \
     --body "$(cat <<'EOF'
   ## Summary
   <what was implemented>

   ## Test plan
   <commands run + result>

   <CLOSES_OR_PART_OF>
   EOF
   )"
   ```
   - If base is the **default branch**: write `Closes #<n>` (auto-closes
     the issue on merge).
   - If base is an **integration branch**: write `Part of #<n>` (the
     `/epic` flow closes the child explicitly on merge into integration).
4. Capture the PR number/URL.
5. **Move the board Status to In Review** (the skill owns this transition):
   ```bash
   .claude/scripts/set-status.sh <n> "In Review"
   ```

**Do NOT `gh pr merge` here.** This skill never auto-merges. Auto-merge
into an integration branch is `/epic next`'s call.

## Step 6 — Local review gate (the Codex replacement)

There is no hosted review bot. The gate is a fresh-context **reviewer**
pass on the pushed PR, plus the project commands:

1. Spawn **reviewer** against `git diff origin/<base>...HEAD` for the PR
   (same prompt shape as Step 4.5, fresh context). Also confirm the
   project's test + lint commands pass on the pushed branch.
2. Classify the outcome:
   - **clean** — commands pass, 0 P0/P1. Exit gate `clean`.
   - **actionable** — P0/P1 found. Go to step 3 (max 2 rounds).
   - **failed** — a command broke and coder couldn't green it. Exit
     `failed`.
3. **Fix round** (if round ≤ 2): spawn **coder** with the findings,
   commit `fix(#<n>): address review`, push, re-spawn reviewer. Increment
   round, loop to step 2.
4. After 2 rounds (or on `clean`/`failed`), exit with the final outcome.

Post the gate summary as a PR comment so it's visible on GitHub:
`gh pr comment <pr> --body "review gate: <outcome> — <one-line>"`.

## Step 7 — Hand back

Print the final outcome line and the PR URL. Don't auto-merge; don't
close the issue (the merge / `/epic` flow does that). Outcomes:

- `clean — PR <url>, review gate passed, ready to merge`
- `actionable — PR <url>, review gate still has findings after 2 rounds,
  leaving for your review. Summary: <one paragraph>`
- `failed — PR <url>, <command> broke, leaving for your review`

If invoked from `/epic next` or `/sprint`, **return the outcome string**
so the caller can decide whether to merge.

## Error handling

- Issue doesn't exist / can't be fetched → tell the user immediately.
- Branch already exists → ask whether to continue on it or start fresh.
- Test command crashes (not just fails) → report and stop before the PR.
- `gh pr create` fails because a PR already exists → capture that PR's
  number and skip to Step 6.
