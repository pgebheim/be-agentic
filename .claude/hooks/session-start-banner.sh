#!/usr/bin/env bash
# session-start-banner.sh — SessionStart hook.
#
# Shows a one-time "New here? Run /tutorial" banner ONLY when this clone
# isn't wired to a GitHub board yet (no .claude/config.sh). Once the user
# has run setup.sh (or the tutorial's Segment 0), config.sh exists and this
# hook stays silent — so it nudges newcomers without nagging working devs.
#
# Emits JSON on stdout:
#   - systemMessage      → the banner the user sees immediately
#   - additionalContext  → primes Claude to offer /tutorial on the first turn
# Reads the SessionStart payload on stdin (we only peek at .source).

set -uo pipefail

# Only greet on a fresh start or resume — not on every compact/clear.
SRC="$(cat 2>/dev/null | { jq -r '.source // "startup"' 2>/dev/null || echo startup; })"
case "$SRC" in
  startup|resume) ;;
  *) exit 0 ;;
esac

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
[ -n "$ROOT" ] || exit 0                       # not in a repo: stay quiet
[ -f "$ROOT/.claude/config.sh" ] && exit 0     # already set up: stay quiet

BANNER="👋 New here? This repo is an interactive tutorial. Run  /tutorial  and Claude will walk you through it — setup → plan a ticket → turn it into an epic → run it autonomously → close it. (Or read TUTORIAL.md.)"
CONTEXT="The user appears to be on a freshly-cloned copy of this tutorial repo (no .claude/config.sh yet, so the board isn't wired to their account). If they greet you, ask how to start, or seem unsure what to do, proactively offer to run the /tutorial skill, which guides them through setup and the full workflow. Don't force it if they have a specific task in mind."

# Compact JSON without requiring jq for output construction.
printf '{"suppressOutput":true,"systemMessage":%s,"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":%s}}\n' \
  "$(printf '%s' "$BANNER"  | jq -Rs .)" \
  "$(printf '%s' "$CONTEXT" | jq -Rs .)"
