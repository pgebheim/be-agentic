#!/usr/bin/env bash
# set-status.sh <issue-number> <Status>  — set a card's Project board Status.
#
# This is how the skills OWN status transitions (the Kanban reflects work as it
# happens, the way Linear's native integration used to): /rig-task sets
# "In Progress" on start and "In Review" when the PR opens; /rig-epic sets the
# epic card "In Progress" on start. "Done" is handled by GitHub's built-in
# "Item closed -> Done" workflow. The dispatcher's reconcile is only a backstop
# for steps a (headless) agent skips.
#
# NOTE: rig's skills don't call this script directly (they drive tracker
# state themselves via gh/Linear MCP calls per .rig/config.json). It remains
# available for /dispatch and any manual use.
#
# Usage:  .claude/scripts/set-status.sh 37 "In Progress"
#
# Best-effort: prints a one-line result; never fails the caller (exit 0 even if
# the board can't be reached — losing a status nudge must not break the build).
set -uo pipefail
OWNER="${DISPATCH_OWNER:-pgebheim}"
PROJECT="${DISPATCH_PROJECT:-1}"
n="${1:?usage: set-status.sh <issue#> <Status>}"
want="${2:?usage: set-status.sh <issue#> <Status>}"

# Resolve project id + Status field id + the option id for "$want" in one query.
read -r PID FID OPT < <(
  gh api graphql -f query='query($o:String!,$num:Int!){user(login:$o){projectV2(number:$num){id field(name:"Status"){... on ProjectV2SingleSelectField{id options{id name}}}}}}' \
    -f o="$OWNER" -F num="$PROJECT" \
    --jq ".data.user.projectV2 | .id, .field.id, ((.field.options[] | select(.name==\"$want\") | .id) // \"\")" 2>/dev/null | tr '\n' ' '
)

if [ -z "${PID:-}" ] || [ -z "${OPT:-}" ]; then
  echo "set-status: skipped #$n -> $want (board unreachable or status not found)" >&2
  exit 0
fi

# Find the project item for this issue (REST-cheap path not available for
# Projects v2; this is GraphQL, but it runs only at transitions, not in a loop).
ITEM="$(gh project item-list "$PROJECT" --owner "$OWNER" --limit 200 --format json 2>/dev/null \
  | python3 -c "import sys,json;print(next((it['id'] for it in json.load(sys.stdin,strict=False)['items'] if it.get('content',{}).get('number')==$n),''))" 2>/dev/null)"

if [ -z "$ITEM" ]; then
  echo "set-status: skipped #$n -> $want (item not on board)" >&2
  exit 0
fi

if gh project item-edit --id "$ITEM" --project-id "$PID" --field-id "$FID" --single-select-option-id "$OPT" >/dev/null 2>&1; then
  echo "#$n -> $want"
else
  echo "set-status: failed #$n -> $want" >&2
fi
exit 0
