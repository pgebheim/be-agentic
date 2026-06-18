#!/usr/bin/env bash
# setup.sh — one-time bootstrap for the portable multi-agent workflow.
#
# Point this cloned repo at YOUR GitHub account: create a Project (v2) board
# with the Status columns the workflow expects, create the labels, and write
# .claude/config.sh so every skill (/dispatch, /ticket, /epic, /implement, …)
# talks to your board instead of the template author's.
#
# Usage:
#   .claude/setup.sh             # bootstrap (creates board + labels + config)
#   .claude/setup.sh --check     # preflight only: gh/git/version/scopes. No changes.
#   .claude/setup.sh --dry-run   # print every action, mutate nothing
#   .claude/setup.sh --title "My Board"   # override the Project title
#
# Re-runnable: if .claude/config.sh already names a project, it reuses it
# instead of creating another; label creation is idempotent.
#
# Prerequisites (the script verifies these and tells you how to fix them):
#   - git
#   - gh (GitHub CLI) >= 2.20, authenticated (`gh auth login`)
#   - gh token scopes: `repo` and `project`  (add with:
#       gh auth refresh -s project,read:project,repo )

set -uo pipefail

# ---- args ----------------------------------------------------------------
DRY=0; CHECK=0; TITLE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=1 ;;
    --check)   CHECK=1 ;;
    --title)   shift; TITLE="${1:-}" ;;
    -h|--help) sed -n '2,30p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1 (try --help)"; exit 2 ;;
  esac
  shift
done

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
say()  { printf '%s\n' "$*"; }
ok()   { printf '  ok   %s\n' "$*"; }
warn() { printf '  warn %s\n' "$*"; }
fail() { printf '  FAIL %s\n' "$*" >&2; }
die()  { printf '\nsetup: %s\n' "$*" >&2; exit 1; }

say "── setup ── portable multi-agent workflow bootstrap$([ $DRY = 1 ] && echo '  (DRY-RUN)')"

# ---- 1. preflight --------------------------------------------------------
say ""
say "1) preflight"
[ -n "$ROOT" ] || die "not inside a git repository — clone the repo and run this from within it."

command -v git >/dev/null 2>&1 && ok "git present" || die "git not found on PATH."

if ! command -v gh >/dev/null 2>&1; then
  die "gh (GitHub CLI) not found. Install it: https://cli.github.com/  then re-run."
fi
GH_VER="$(gh --version 2>/dev/null | sed -nE '1s/.*gh version ([0-9]+\.[0-9]+).*/\1/p')"
GH_MAJ="${GH_VER%%.*}"; GH_MIN="${GH_VER##*.}"
if [ "${GH_MAJ:-0}" -gt 2 ] || { [ "${GH_MAJ:-0}" -eq 2 ] && [ "${GH_MIN:-0}" -ge 20 ]; }; then
  ok "gh $GH_VER (>= 2.20, supports Projects v2)"
else
  die "gh $GH_VER is too old for Projects v2 commands. Upgrade to >= 2.20."
fi

if ! gh auth status >/dev/null 2>&1; then
  die "gh is not authenticated. Run:  gh auth login   then re-run this script."
fi
VIEWER="$(gh api graphql -f query='query{viewer{login}}' --jq '.data.viewer.login' 2>/dev/null)"
[ -n "$VIEWER" ] || die "could not read your GitHub login via gh — check 'gh auth status'."
ok "authenticated as @$VIEWER"

# Scope checks: 'project' (Projects v2) and 'repo' (issues/labels/PRs).
SCOPE_FIX="gh auth refresh -s project,read:project,repo"
if gh project list --owner "$VIEWER" --limit 1 >/dev/null 2>&1; then
  ok "'project' scope present"
else
  fail "missing 'project' scope (needed to create/manage the board)."
  die "add the scopes you need, then re-run:\n    $SCOPE_FIX"
fi
if gh api repos/"$VIEWER"/"$(basename "$ROOT")" >/dev/null 2>&1 || gh repo view >/dev/null 2>&1; then
  ok "'repo' scope present"
else
  warn "could not confirm 'repo' scope; if label/issue creation fails, run: $SCOPE_FIX"
fi

# Soft toolchain check: the project's Build command (from AGENTS.md) is on PATH.
if [ -f "$ROOT/AGENTS.md" ]; then
  BUILD_CMD="$(grep -iE '\*\*Build:\*\*' "$ROOT/AGENTS.md" 2>/dev/null | grep -oE '`[^`]+`' | head -1 | tr -d '`')"
  BIN="${BUILD_CMD%% *}"
  if [ -n "$BIN" ]; then
    if command -v "$BIN" >/dev/null 2>&1; then ok "build toolchain '$BIN' present"
    else warn "build command '$BUILD_CMD' (from AGENTS.md) — '$BIN' not on PATH. Install it to run the project's tests."; fi
  fi
fi

if [ "$CHECK" = 1 ]; then
  say ""
  say "preflight complete — all required checks passed. Re-run without --check to bootstrap."
  exit 0
fi

# ---- 2. resolve owner + repo --------------------------------------------
say ""
say "2) target repo"
OWNER="${DISPATCH_OWNER:-$VIEWER}"
REPO="$(gh repo view --json nameWithOwner --jq '.nameWithOwner' 2>/dev/null)"
[ -n "$REPO" ] || die "could not resolve the current repo (is 'origin' set to a GitHub repo you own?)."
REPO_OWNER="${REPO%%/*}"
ok "repo: $REPO"
if [ "$REPO_OWNER" != "$VIEWER" ] && [ "$REPO_OWNER" != "$OWNER" ]; then
  warn "this repo is owned by '$REPO_OWNER', not you (@$VIEWER)."
  warn "you're probably on the template itself. Create your own copy first:"
  warn "  GitHub → 'Use this template', or:  gh repo create <name> --template $REPO --private --clone"
  warn "then run this script inside YOUR clone. Continuing would provision a board for '$REPO'."
fi

# ---- 3. project board ----------------------------------------------------
say ""
say "3) Project board"
PNUM=""
# Reuse an already-configured board if present.
if [ -f "$ROOT/.claude/config.sh" ]; then
  # shellcheck disable=SC1091
  EXIST="$( ( . "$ROOT/.claude/config.sh" 2>/dev/null; printf '%s' "${DISPATCH_PROJECT:-}" ) )"
  if [ -n "$EXIST" ] && gh project view "$EXIST" --owner "$OWNER" >/dev/null 2>&1; then
    PNUM="$EXIST"
    ok "reusing the project already in .claude/config.sh: #$PNUM"
  fi
fi

TITLE="${TITLE:-${REPO##*/} — agentic board}"
if [ -z "$PNUM" ]; then
  if [ "$DRY" = 1 ]; then
    say "  [dry-run] gh project create --owner $OWNER --title \"$TITLE\""
    PNUM="<new>"
  else
    PNUM="$(gh project create --owner "$OWNER" --title "$TITLE" --format json --jq '.number' 2>/dev/null)"
    [ -n "$PNUM" ] || die "failed to create the Project board (check 'project' scope and that --owner '$OWNER' is correct)."
    ok "created Project #$PNUM  \"$TITLE\""
  fi
fi

# ---- 4. Status field: the five columns the workflow expects --------------
say ""
say "4) Status columns (Backlog / Todo / In Progress / In Review / Done)"
if [ "$DRY" = 1 ]; then
  say "  [dry-run] set the Project's Status single-select field to the 5 options above"
else
  FID="$(gh api graphql -f o="$OWNER" -F n="$PNUM" -f query='
    query($o:String!,$n:Int!){user(login:$o){projectV2(number:$n){
      field(name:"Status"){... on ProjectV2SingleSelectField{id}}}}}' \
    --jq '.data.user.projectV2.field.id' 2>/dev/null)"
  [ -n "$FID" ] || die "could not find the Project's 'Status' field."
  if gh api graphql -f fieldId="$FID" -f query='
    mutation($fieldId:ID!){
      updateProjectV2Field(input:{
        fieldId:$fieldId,
        singleSelectOptions:[
          {name:"Backlog",     color:GRAY,   description:"Parked; the dispatcher ignores it"},
          {name:"Todo",        color:BLUE,   description:"Ready to start — the go signal"},
          {name:"In Progress", color:YELLOW, description:"Being worked"},
          {name:"In Review",   color:ORANGE, description:"PR open"},
          {name:"Done",        color:GREEN,  description:"Merged / closed"}
        ]
      }){ projectV2Field{ ... on ProjectV2SingleSelectField{ id } } }
    }' >/dev/null 2>&1; then
    ok "Status field configured with the 5 workflow columns"
  else
    die "failed to set Status options (the GraphQL mutation was rejected)."
  fi
fi

# ---- 5. link the project to the repo ------------------------------------
say ""
say "5) link board to repo"
if [ "$DRY" = 1 ]; then
  say "  [dry-run] gh project link $PNUM --owner $OWNER --repo $REPO"
else
  if gh project link "$PNUM" --owner "$OWNER" --repo "$REPO" >/dev/null 2>&1; then
    ok "linked Project #$PNUM to $REPO"
  else
    warn "could not auto-link the project to the repo (you can link it later in the Project UI)."
  fi
fi

# ---- 6. labels -----------------------------------------------------------
say ""
say "6) labels"
mklabel() { # name color description
  if [ "$DRY" = 1 ]; then say "  [dry-run] gh label create $1"; return; fi
  gh label create "$1" --repo "$REPO" --color "$2" --description "$3" >/dev/null 2>&1 \
    || gh label edit "$1" --repo "$REPO" --color "$2" --description "$3" >/dev/null 2>&1
}
mklabel epic        5319E7 "Parent epic (integration branch)"
mklabel feature     1D76DB "Child of an epic"
mklabel sprint      0E8A16 "Independent ticket, lands on main"
mklabel in-progress FBCA04 "Being worked"
mklabel p1 B60205 "Urgent"
mklabel p2 D93F0B "High"
mklabel p3 FBCA04 "Normal"
mklabel p4 C2E0C6 "Low"
[ "$DRY" = 1 ] || ok "labels created/updated (epic, feature, sprint, in-progress, p1–p4)"

# ---- 7. write .claude/config.sh -----------------------------------------
say ""
say "7) write .claude/config.sh"
if [ "$DRY" = 1 ]; then
  say "  [dry-run] write .claude/config.sh with OWNER=$OWNER REPO=$REPO PROJECT=$PNUM"
else
  cat > "$ROOT/.claude/config.sh" <<EOF
# .claude/config.sh — generated by .claude/setup.sh on $(date -u +%Y-%m-%dT%H:%MZ).
# Per-repo board location. Git-ignored. Env vars set in your shell take
# precedence over these (the := only fills unset values).
: "\${DISPATCH_OWNER:=$OWNER}"
: "\${DISPATCH_REPO:=$REPO}"
: "\${DISPATCH_PROJECT:=$PNUM}"
export DISPATCH_OWNER DISPATCH_REPO DISPATCH_PROJECT
EOF
  ok "wrote .claude/config.sh (owner=$OWNER repo=$REPO project=$PNUM)"
fi

# ---- 8. two manual clicks the API can't do for you -----------------------
PURL="https://github.com/users/$OWNER/projects/$PNUM"
say ""
say "8) two one-time clicks in the Project UI (GitHub's built-in Project"
say "   'workflows' aren't settable via the API yet):"
say "   open:  $PURL  →  ⋯  →  Workflows"
say "   a) enable 'Auto-add to project'   → filter to repo: $REPO"
say "        (so new issues land on the board automatically)"
say "   b) enable 'Item closed → Done'    (optional — the dispatcher's reconcile"
say "        also moves closed issues to Done on its next tick)"

# ---- done ----------------------------------------------------------------
say ""
if [ "$DRY" = 1 ]; then
  say "dry-run complete — nothing was created. Re-run without --dry-run to apply."
else
  say "setup complete."
  say "  board:  $PURL"
  say "  config: .claude/config.sh"
  say ""
  say "next: do the two clicks above, then start the tutorial — TUTORIAL.md"
  say "      (quick check anytime:  .claude/scripts/dispatch.sh --dry-run )"
fi
