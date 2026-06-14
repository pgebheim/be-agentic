#!/usr/bin/env bash
# inspect.sh — READ-ONLY status of dispatched work. Mutates nothing.
#
# Reads the sources of truth — dispatch lock files (running PIDs), each
# implementer's git worktree (the code as it's being written), the
# streamed logs, the Project board, and PRs — and summarizes them.
#
#   inspect.sh            # aggregate: everything in flight at a glance
#   inspect.sh <n>        # deep dive on one ticket (worktree diff + activity)
#
# Safe to run anywhere (main session for a quick check, or a dedicated
# read-only observer session). Loop it for a live dashboard:
#   /loop 30s /inspect
#
OWNER="${DISPATCH_OWNER:-pgebheim}"
REPO="${DISPATCH_REPO:-pgebheim/be-agentic}"
PROJECT="${DISPATCH_PROJECT:-1}"

set -uo pipefail
ROOT="$(git rev-parse --show-toplevel)"
DDIR="$ROOT/.claude/dispatch"
ARG="${1:-}"

alive() { local lf="$DDIR/$1.lock"; [ -f "$lf" ] && kill -0 "$(cat "$lf" 2>/dev/null)" 2>/dev/null; }
uptime_of() { ps -o etime= -p "$(cat "$DDIR/$1.lock" 2>/dev/null)" 2>/dev/null | tr -d ' '; }
wt_for() { git -C "$ROOT" worktree list --porcelain 2>/dev/null \
  | awk -v n="$1" '/^worktree /{p=$2} /^branch /{ if ($2 ~ "refs/heads/(feat|fix)/"n"-") print p }' | head -1; }

# board status for an issue number (or "—")
board_status() { echo "$ITEMS_JSON" | python3 -c "
import sys,json
n=int('$1')
for it in json.load(sys.stdin)['items']:
    if it.get('content',{}).get('number')==n: print(it.get('status') or '(no status)'); break
else: print('—')
"; }

# format the last K activity lines from a dispatch log (handles stream-json
# JSONL and falls back to plain text)
fmt_log() { python3 - "$1" "$2" <<'PY'
import sys, json
path, k = sys.argv[1], int(sys.argv[2])
try: raw = open(path).read().splitlines()
except OSError: print("    (no log yet)"); raise SystemExit
out=[]
for ln in raw:
    ln=ln.strip()
    if not ln: continue
    try: ev=json.loads(ln)
    except Exception: out.append(("|", ln[:140])); continue
    t=ev.get("type")
    if t=="assistant":
        for c in ev.get("message",{}).get("content",[]):
            if c.get("type")=="text" and c.get("text","").strip():
                out.append(("·", c["text"].strip().replace("\n"," ")[:140]))
            elif c.get("type")=="tool_use":
                inp=c.get("input",{}) or {}
                s=inp.get("command") or inp.get("file_path") or inp.get("description") or inp.get("prompt") or ""
                out.append(("→", f"{c.get('name')}: {str(s).strip().splitlines()[0][:100] if s else ''}".rstrip(': ')))
    elif t=="result":
        out.append(("✓", f"finished ({ev.get('subtype','result')})"))
if not out: print("    (log present, no activity parsed yet)")
for sym,msg in out[-k:]: print(f"    {sym} {msg}")
PY
}

# ---- gather once -------------------------------------------------------
ITEMS_JSON="$(gh project item-list "$PROJECT" --owner "$OWNER" --limit 100 --format json 2>/dev/null)"

# running tickets = lock files with a live PID
running=()
for lf in "$DDIR"/*.lock; do
  [ -e "$lf" ] || continue
  n="$(basename "$lf" .lock)"
  alive "$n" && running+=("$n")
done

# ======================================================================
# DEEP DIVE — inspect.sh <n>
# ======================================================================
if [ -n "$ARG" ] && [ "$ARG" != "--help" ]; then
  n="$ARG"
  title="$(gh issue view "$n" --repo "$REPO" --json title --jq '.title' 2>/dev/null)"
  echo "── #$n  $title ──"
  if alive "$n"; then echo "  state: RUNNING (pid $(cat "$DDIR/$n.lock"), up $(uptime_of "$n"))"
  else echo "  state: not running"; fi
  echo "  board: $(board_status "$n")"
  wt="$(wt_for "$n")"
  if [ -n "$wt" ]; then
    echo "  worktree: $wt"
    echo "  diff vs main:"
    git -C "$wt" diff --stat origin/main...HEAD 2>/dev/null | sed 's/^/    /' | tail -20
    unc="$(git -C "$wt" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
    echo "  uncommitted changes in worktree: $unc file(s)"
    echo "  recent commits:"
    git -C "$wt" log --oneline origin/main..HEAD 2>/dev/null | sed 's/^/    /' | head -8
  else
    echo "  worktree: (none found yet)"
  fi
  pr="$(gh pr list --repo "$REPO" --state all --json number,state,isDraft,headRefName \
        --jq ".[] | select(.headRefName|test(\"(feat|fix)/$n-\")) | \"#\(.number) [\(.state)\(if .isDraft then \", draft\" else \"\" end)]\"" 2>/dev/null | head -1)"
  echo "  PR: ${pr:-none}"
  echo "  recent activity (log):"
  fmt_log "$DDIR/$n.log" 14
  exit 0
fi

# ======================================================================
# AGGREGATE — inspect.sh
# ======================================================================
echo "── inspect · ${#running[@]} running ──"
if [ "${#running[@]}" -gt 0 ]; then
  for n in "${running[@]}"; do
    title="$(gh issue view "$n" --repo "$REPO" --json title --jq '.title' 2>/dev/null | cut -c1-32)"
    wt="$(wt_for "$n")"
    stat="$( [ -n "$wt" ] && git -C "$wt" diff --shortstat origin/main...HEAD 2>/dev/null | sed 's/^ *//' )"
    pr="$(gh pr list --repo "$REPO" --state open --json number,headRefName --jq ".[] | select(.headRefName|test(\"(feat|fix)/$n-\")) | \"PR #\(.number)\"" 2>/dev/null | head -1)"
    printf "  #%-3s %-32s %-13s up %-7s %s\n" "$n" "$title" "$(board_status "$n")" "$(uptime_of "$n")" "${pr:-no PR}"
    [ -n "$stat" ] && echo "        wt: $stat"
    fmt_log "$DDIR/$n.log" 1 | sed 's/^    /        /'
  done
else
  echo "  (nothing dispatched is running)"
fi

# board column tally
echo "  board: $(echo "$ITEMS_JSON" | python3 -c "
import sys,json,collections
c=collections.Counter(it.get('status') for it in json.load(sys.stdin)['items'])
order=['Backlog','Todo','In Progress','In Review','Done']
print(' · '.join(f'{k} {c[k]}' for k in order if c.get(k)))
")"

# what's sitting in Todo (the dispatcher's input queue)
todo="$(echo "$ITEMS_JSON" | python3 -c "
import sys,json
ns=[str(it['content']['number']) for it in json.load(sys.stdin)['items'] if it.get('status')=='Todo' and it.get('content')]
print(', '.join('#'+n for n in ns) if ns else '(empty)')
")"
echo "  todo queue: $todo"
