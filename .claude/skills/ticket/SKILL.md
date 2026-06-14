---
name: ticket
description: "Create, view, move, or manage tickets on the GitHub Issues board. Triggers on: 'ticket', 'create ticket', 'move ticket', 'ticket board', 'show tickets', 'list tickets', 'init board'."
argument-hint: "[action] [args] — e.g. 'init', 'create Add login page', 'show 18', 'board', 'move 18 done', 'deps 18'"
allowed-tools: [Bash, Read]
---

# Ticket Manager (GitHub Issues)

Manage the work board, which is **GitHub Issues** in this repo. All state
lives in GitHub via `gh` — there is no external tracker. See
`.claude/WORKFLOW.md` for the full issue model (labels, dependency
convention, status mapping).

## Arguments

The user invoked this with: `$ARGUMENTS`. Parse it as one of the actions
below. With no args, default to `board`.

## `init` — one-time board setup

Create the labels the workflow uses (idempotent — `|| true` past
"already exists"):

```bash
gh label create epic        --color 5319E7 --description "Parent epic (integration branch)" 2>/dev/null || true
gh label create feature     --color 1D76DB --description "Child of an epic"                  2>/dev/null || true
gh label create sprint      --color 0E8A16 --description "Independent ticket, lands on main" 2>/dev/null || true
gh label create in-progress --color FBCA04 --description "Being worked"                      2>/dev/null || true
gh label create p1 --color B60205 --description "Urgent" 2>/dev/null || true
gh label create p2 --color D93F0B --description "High"   2>/dev/null || true
gh label create p3 --color FBCA04 --description "Normal" 2>/dev/null || true
gh label create p4 --color C2E0C6 --description "Low"    2>/dev/null || true
```

Report which labels now exist (`gh label list`).

## `board` or `list` (default)

```bash
gh issue list --state open --limit 50 \
  --json number,title,labels,assignees,state \
  --jq '.[] | "\(.number)\t\(.title)\t[\([.labels[].name]|join(","))]\t\(if (.assignees|length)>0 then "@"+.assignees[0].login else "—" end)"'
```

Group the output for the user by label into **Epics**, **Features**,
**Sprint**, and **Other**, and show assignee/in-progress state. Mention
closed-recently if useful (`gh issue list --state closed --limit 10`).

## `show <n>`

```bash
gh issue view <n> --comments
```
Summarize: title, labels, body (goal/AC/steps), `Depends on:` line,
linked PRs, and current status (open/assigned/in-progress/closed).

## `create <title>` or `new <title>`

```bash
gh issue create --title "<title>" --label sprint --label p3
```
Then ask whether to add a body (goal / acceptance criteria / depends-on).
If yes, update it: `gh issue edit <n> --body "<markdown>"`. Default label
is `sprint` (independent) unless the user says it's part of an epic — then
use `feature` and add `Part of #<epic>` to the body.

## `move <n> <status>`

Issues are open/closed; richer status is labels + assignment (see
WORKFLOW.md):

- `todo` / `backlog` → ensure open, remove `in-progress`:
  `gh issue edit <n> --remove-label in-progress`
- `in-progress` → `gh issue edit <n> --add-label in-progress` and assign:
  `gh issue edit <n> --add-assignee @me`
- `review` → leave open; the linked PR being non-draft represents review.
- `done` / `close` → `gh issue close <n>`
- `reopen` → `gh issue reopen <n>`

## `edit <n>`

`gh issue view <n>`, show it, let the user describe changes, apply with
`gh issue edit <n> [--title ...] [--body ...] [--add-label ...]`.

## `deps <n>`

`gh issue view <n> --json body` and parse the `Depends on: #a, #b` line.
Show what blocks this ticket and grep open issues whose body lists this
ticket as a dependency (`gh issue list --search "Depends on: #<n>"`).

## Priority labels

critical/urgent → `p1`, high → `p2`, normal → `p3`, low → `p4`.

## Notes

- Never invent a tracker; the issues ARE the board.
- This skill is read/CRUD only — it never spawns coding agents or opens
  PRs. Use `/implement`, `/sprint`, `/epic` for execution.
