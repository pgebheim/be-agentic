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
for it in json.load(sys.stdin, strict=False)['items']:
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

# ---- modes that don't need the bash gather ----------------------------
if [ "$ARG" = "--help" ]; then
  cat <<'USAGE'
inspect.sh            read-only aggregate of in-flight dispatched work
inspect.sh <n>        deep dive on one ticket (worktree diff + activity)
inspect.sh --json     structured JSON for tooling (feeds be-dash)
inspect.sh --watch    pretty live dashboard (Rust be-dash) on a refresh loop
USAGE
  exit 0
fi

if [ "$ARG" = "--watch" ]; then
  # pretty live dashboard: build the Rust renderer once, then refresh in place.
  # Board reads go through gh's GraphQL API (5000/hr, shared across all tools),
  # so default to a gentle 30s — a left-open dashboard at 6s can exhaust the
  # budget on its own. Override with DISPATCH_WATCH_SECS for a snappier refresh.
  secs="${DISPATCH_WATCH_SECS:-30}"
  bin="$ROOT/target/debug/be-dash"
  command -v cargo >/dev/null 2>&1 && ( cd "$ROOT" && cargo build -q -p be-dash 2>/dev/null )
  if [ -x "$bin" ]; then
    # Live, flicker-free: gather the frame first (old frame stays on screen),
    # then home the cursor and overwrite in place — no clear/blank gap. The
    # renderer's per-line \033[K + trailing \033[J erase stale content. Hide
    # the cursor while running; restore it on exit.
    printf '\033[2J\033[H\033[?25l'
    trap 'printf "\033[?25h\n"' EXIT INT TERM
    while true; do
      frame="$( "$0" --json | "$bin" )"
      printf '\033[H%s' "$frame"
      sleep "$secs"
    done
  else
    echo "be-dash unavailable (no cargo build) — plain-text refresh" >&2
    while true; do clear; "$0"; sleep "$secs"; done
  fi
fi

if [ "$ARG" = "--json" ]; then
  DDIR="$DDIR" OWNER="$OWNER" REPO="$REPO" PROJECT="$PROJECT" python3 - <<'PY'
import json, subprocess, os, glob, re
from collections import Counter
OWNER=os.environ.get("OWNER","pgebheim"); PROJECT=os.environ.get("PROJECT","1")
REPO=os.environ.get("REPO","pgebheim/be-agentic"); DDIR=os.environ["DDIR"]
def sh(a):
    try: return subprocess.run(a, capture_output=True, text=True, timeout=25).stdout
    except Exception: return ""
def alive(pid):
    try: os.kill(int(pid), 0); return True
    except Exception: return False
# Board read (GraphQL) — on failure (rate limit, auth) degrade gracefully:
# surface the error but still show the LOCAL running implementers below,
# instead of a silently-empty board that looks like "no work".
ERR=None
_b=subprocess.run(["gh","project","item-list",PROJECT,"--owner",OWNER,"--limit","100","--format","json"], capture_output=True, text=True)
if _b.returncode!=0 or not _b.stdout.strip():
    lines=(_b.stderr or "").strip().splitlines()
    msg=lines[-1] if lines else "board read failed"
    if "rate limit" in msg.lower() or "unknown owner type" in msg.lower(): msg="GitHub API rate limit — board unavailable"
    ERR=msg[:90]; items=[]
else:
    items=json.loads(_b.stdout, strict=False).get("items",[])
status_by={}; title_by={}
for it in items:
    c=it.get("content") or {}
    if c.get("number") is not None:
        status_by[c["number"]]=it.get("status"); title_by[c["number"]]=c.get("title","")
board=Counter(it.get("status") for it in items if it.get("status"))
todo=["#%d"%it["content"]["number"] for it in items if it.get("status")=="Todo" and it.get("content")]
wt_by={}; cur=None
for ln in sh(["git","worktree","list","--porcelain"]).splitlines():
    if ln.startswith("worktree "): cur=ln[9:]
    elif ln.startswith("branch "):
        m=re.search(r'refs/heads/(?:feat|fix)/(\d+)-', ln)
        if m: wt_by[int(m.group(1))]=cur
pr_by={}
for p in json.loads(sh(["gh","pr","list","--repo",REPO,"--state","open","--json","number,headRefName"]) or "[]"):
    m=re.match(r'(?:feat|fix)/(\d+)-', p.get("headRefName",""))
    if m: pr_by[int(m.group(1))]="#%d"%p["number"]
running=[]
for lf in sorted(glob.glob(os.path.join(DDIR,"*.lock"))):
    try: n=int(os.path.basename(lf)[:-5])
    except ValueError: continue
    pid=open(lf).read().strip()
    if not alive(pid): continue
    up=sh(["ps","-o","etime=","-p",pid]).strip()
    added=removed=files=0; wt=wt_by.get(n)
    if wt:
        for ln in sh(["git","-C",wt,"diff","--numstat","origin/main"]).splitlines():
            p=ln.split("\t")
            if len(p)==3:
                files+=1
                try: added+=int(p[0]); removed+=int(p[1])
                except ValueError: pass
    act=""; logf=os.path.join(DDIR,"%d.log"%n)
    if os.path.exists(logf):
        for ln in reversed(open(logf, errors="replace").read().splitlines()):
            ln=ln.strip()
            if not ln: continue
            try: e=json.loads(ln)
            except Exception: continue
            if e.get("type")=="assistant":
                hit=False
                for c in e.get("message",{}).get("content",[]):
                    if c.get("type")=="tool_use":
                        inp=c.get("input") or {}
                        s=inp.get("command") or inp.get("file_path") or inp.get("description") or ""
                        s=str(s).strip().splitlines()[0] if s else ""
                        act=("%s: %s"%(c.get("name"),s)).strip(": "); hit=True; break
                    if c.get("type")=="text" and c.get("text","").strip():
                        act=c["text"].strip().replace("\n"," ")[:80]; hit=True; break
                if hit: break
    running.append(dict(n=n, title=title_by.get(n,""), status=status_by.get(n) or "—",
                        up=up, added=added, removed=removed, files=files,
                        pr=pr_by.get(n,"—"), activity=act or "…"))
print(json.dumps(dict(running=running, board=dict(board), todo=todo, error=ERR)))
PY
  exit 0
fi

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
