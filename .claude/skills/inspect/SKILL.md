---
name: inspect
description: "Read-only status of in-flight dispatched work — what's running, how far each has gotten (live worktree diff), and recent activity. Mutates nothing. Run on the main thread for a quick check or in a dedicated observer session. Triggers on: 'inspect', 'what's running', 'status of the agents', 'how's #N going', 'watch the work'."
argument-hint: "[<issue-number>] — e.g. '9' for a deep dive; no args = aggregate of everything in flight"
allowed-tools: [Bash, Read]
---

# Inspect (read-only)

Answers "what's running and how is it going?" without attaching to any
live session — so you never get tangled in interleaved output from
multiple implementers. It reads the **sources of truth** and summarizes:

- **dispatch locks** (`.claude/dispatch/*.lock`) → which implementers are
  alive, and for how long;
- each implementer's **git worktree** → the code as it's being written
  (`git diff --stat`), which is the real-time window into progress;
- the **streamed logs** (`.claude/dispatch/<n>.log`, stream-json) → recent
  reasoning and tool-calls;
- the **Project board** and **PRs** → where each card sits.

This skill changes nothing. That's deliberate: run it on your main thread
for a glance, or keep it open in a **separate read-only observer session**
(a "control" window) and interrogate it while the implementers work — it
can report but never disturb them. See `.claude/WORKFLOW.md`.

## Arguments (`$ARGUMENTS`)

- *(none)* — **aggregate**: one line per running implementer (board
  column, uptime, worktree diff size, latest activity, PR), plus the board
  column tally and what's queued in Todo.
- `<n>` — **deep dive** on one ticket: process state + uptime, board
  column, the worktree path and its **diff vs main** (+ recent commits +
  uncommitted file count), the PR and its draft/state, and the last ~14
  formatted activity lines from the log.

## Procedure

1. Aggregate → run `.claude/scripts/inspect.sh`.
   Deep dive → run `.claude/scripts/inspect.sh <n>`.
2. Present the engine's output. If the user asked a specific question
   ("why is #13 stuck?", "what's #9 editing?"), answer it from the deep
   dive — point at the worktree diff (what code exists) and the activity
   trace (what it's doing). If a worktree shows no diff and the log shows
   it waiting, say so plainly.
3. Stay read-only. Never edit, never dispatch, never merge from here — for
   that, use `/dispatch`, `/implement`, or `/epic`.

## Watch mode (pretty live dashboard)

For a continuous view, **don't** use `/loop /inspect` — that runs a full
model turn every tick and its output isn't inline. Instead run the
script's built-in watch mode in a dedicated terminal/tmux pane:

```
.claude/scripts/inspect.sh --watch
```

This builds the Rust renderer (`tools/dash`, `be-dash`) once and refreshes
a styled dashboard in place every `DISPATCH_WATCH_SECS` (**default 30s**) —
a bordered table of running implementers with color-coded status, board
column chips, and the Todo queue. Ctrl-C to quit. No model cost; it only
reads. If `cargo` isn't available it falls back to a plain-text refresh.

**Mind the API budget.** Each refresh reads the board via `gh`'s GraphQL
API (5000 req/hr, shared across all tools and agents), so the default is a
gentle 30s — a left-open dashboard at a few seconds can exhaust the hourly
limit on its own (and then every `gh` call, including the dispatcher's,
fails until reset). Drop `DISPATCH_WATCH_SECS` for a snappier refresh only
when you're actively watching. If the board read is rate-limited, the
dashboard shows a `⚠ rate limit` banner and keeps showing the local
running implementers (their worktree diffs/activity need no API).

Plumbing: `inspect.sh --json` emits the structured snapshot (running
implementers + board counts + queue + any `error`) that `be-dash` renders
— useful on its own for any tooling.

## Notes

- The **worktree diff is the live signal** — git writes happen in real
  time, so you watch files appear and grow even before the log flushes.
- Logs are stream-json (the dispatcher launches implementers with
  `--output-format stream-json`); `/inspect` formats them into
  `· say` / `→ ToolName: …` / `✓ finished` lines. You can also
  `tail -f .claude/dispatch/<n>.log | jq` for the raw stream.
- Nothing running? The aggregate still shows the board tally and Todo
  queue, so it doubles as a "where does everything stand" view.
