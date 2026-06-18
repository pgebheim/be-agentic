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
# Per-repo board config (written by .claude/setup.sh); env wins. See
# .claude/config.sh.example.
__cfg_root="$(git rev-parse --show-toplevel 2>/dev/null)"
[ -n "$__cfg_root" ] && [ -f "$__cfg_root/.claude/config.sh" ] && . "$__cfg_root/.claude/config.sh"
OWNER="${DISPATCH_OWNER:-pgebheim}"
REPO="${DISPATCH_REPO:-pgebheim/be-agentic}"
PROJECT="${DISPATCH_PROJECT:-1}"

set -uo pipefail
ROOT="$(git rev-parse --show-toplevel)"
DDIR="$ROOT/.claude/dispatch"
mkdir -p "$DDIR"   # holds runtime state: lock files, logs, board/pr caches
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
  # The expensive board read (GraphQL) is cached with a TTL (DISPATCH_BOARD_TTL,
  # default 120s), so a frequent refresh only re-reads the cache + cheap LOCAL
  # signals (process, worktree diff, log). So we can refresh snappily (5s) for
  # smooth local updates while the board itself is polled only every ~2 min.
  secs="${DISPATCH_WATCH_SECS:-5}"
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
import json, subprocess, os, glob, re, time
from collections import Counter
OWNER=os.environ.get("OWNER","pgebheim"); PROJECT=os.environ.get("PROJECT","1")
REPO=os.environ.get("REPO","pgebheim/be-agentic"); DDIR=os.environ["DDIR"]
TTL=int(os.environ.get("DISPATCH_BOARD_TTL","120"))
BOARD_CACHE=os.path.join(DDIR,"board.cache.json"); PR_CACHE=os.path.join(DDIR,"pr.cache.json")

def run(a):
    try: return subprocess.run(a, capture_output=True, text=True, timeout=25)
    except Exception:
        class R: pass
        r=R(); r.returncode=1; r.stdout=""; r.stderr="timeout"; return r
def alive(pid):
    try: os.kill(int(pid), 0); return True
    except Exception: return False
def fresh(p):
    return os.path.exists(p) and (time.time()-os.path.getmtime(p))<TTL
def last_activity(logf):
    if not os.path.exists(logf): return ""
    for ln in reversed(open(logf, errors="replace").read().splitlines()):
        ln=ln.strip()
        if not ln: continue
        try: e=json.loads(ln)
        except Exception: continue
        if e.get("type")=="assistant":
            for c in e.get("message",{}).get("content",[]):
                if c.get("type")=="tool_use":
                    inp=c.get("input") or {}
                    s=inp.get("command") or inp.get("file_path") or inp.get("description") or ""
                    s=str(s).strip().splitlines()[0] if s else ""
                    return ("%s: %s"%(c.get("name"),s)).strip(": ")
                if c.get("type")=="text" and c.get("text","").strip():
                    return c["text"].strip().replace("\n"," ")[:80]
    return ""

# Board (GraphQL — the one unavoidable GraphQL call). Cache it with a TTL so a
# frequently-refreshing dashboard reads the cache, not the API; on a live-read
# failure fall back to the last cache instead of going blank.
ERR=None
if fresh(BOARD_CACHE):
    items=json.loads(open(BOARD_CACHE).read(), strict=False).get("items",[])
else:
    r=run(["gh","project","item-list",PROJECT,"--owner",OWNER,"--limit","100","--format","json"])
    if r.returncode==0 and r.stdout.strip():
        open(BOARD_CACHE,"w").write(r.stdout); items=json.loads(r.stdout, strict=False).get("items",[])
    elif os.path.exists(BOARD_CACHE):
        items=json.loads(open(BOARD_CACHE).read(), strict=False).get("items",[])
        ERR="board cached %ds ago (live read failed)"%int(time.time()-os.path.getmtime(BOARD_CACHE))
    else:
        lines=(getattr(r,"stderr","") or "").strip().splitlines(); m=lines[-1] if lines else "board read failed"
        if "rate limit" in m.lower() or "unknown owner" in m.lower(): m="GitHub API rate limit — board unavailable"
        ERR=m[:90]; items=[]

status_by={}; title_by={}
for it in items:
    c=it.get("content") or {}
    if c.get("number") is not None: status_by[c["number"]]=it.get("status"); title_by[c["number"]]=c.get("title","")
board=Counter(it.get("status") for it in items if it.get("status"))
todo=["#%d"%it["content"]["number"] for it in items if it.get("status")=="Todo" and it.get("content")]

# worktree branches (local, free)
wt_by={}; cur=None
for ln in run(["git","worktree","list","--porcelain"]).stdout.splitlines():
    if ln.startswith("worktree "): cur=ln[9:]
    elif ln.startswith("branch "):
        m=re.search(r'refs/heads/(?:feat|fix)/(\d+)-', ln)
        if m: wt_by[int(m.group(1))]=cur

# PRs via REST (separate budget from GraphQL), cached the same way.
pr_by={}
if fresh(PR_CACHE):
    prs=json.loads(open(PR_CACHE).read())
else:
    r=run(["gh","api","repos/%s/pulls?state=open&per_page=100"%REPO,"--jq","[.[]|{number,head:.head.ref}]"])
    if r.returncode==0 and r.stdout.strip():
        open(PR_CACHE,"w").write(r.stdout); prs=json.loads(r.stdout)
    elif os.path.exists(PR_CACHE): prs=json.loads(open(PR_CACHE).read())
    else: prs=[]
for p in prs:
    m=re.match(r'(?:feat|fix)/(\d+)-', p.get("head","") or "")
    if m: pr_by[int(m.group(1))]="#%d"%p["number"]

# Active = live dispatch locks  UNION  board items in In Progress / In Review.
# The union surfaces nested epic children (run inside the epic's session, so
# they have no lock of their own) once their card reaches In Progress.
locks={}
for lf in glob.glob(os.path.join(DDIR,"*.lock")):
    try: n=int(os.path.basename(lf)[:-5])
    except ValueError: continue
    pid=open(lf).read().strip()
    if alive(pid): locks[n]=pid
active=set(locks) | {n for n,st in status_by.items() if st in ("In Progress","In Review")}

running=[]
for n in sorted(active):
    up=run(["ps","-o","etime=","-p",locks[n]]).stdout.strip() if n in locks else ""
    added=removed=files=0; wt=wt_by.get(n)
    if wt:
        for ln in run(["git","-C",wt,"diff","--numstat","origin/main"]).stdout.splitlines():
            p=ln.split("\t")
            if len(p)==3:
                files+=1
                try: added+=int(p[0]); removed+=int(p[1])
                except ValueError: pass
    running.append(dict(n=n, title=title_by.get(n,""), status=status_by.get(n) or "—",
                        up=up, added=added, removed=removed, files=files,
                        pr=pr_by.get(n,"—"), activity=last_activity(os.path.join(DDIR,"%d.log"%n)) or "…"))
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
