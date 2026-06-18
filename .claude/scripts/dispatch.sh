#!/usr/bin/env bash
# dispatch.sh — one tick of the autonomous backlog dispatcher.
#
# Reconciles the GitHub Project board from issue/PR truth, then grabs any
# card in the **Todo** column whose dependencies are met and launches a
# headless implementer for it (a sprint ticket -> `/implement <n>`, an epic
# -> start+run). Inspect progress on the Kanban (cards move Todo -> In
# Progress -> In Review -> Done), the per-ticket logs, and the PRs.
#
# This is the engine behind the `/dispatch` skill. Run it on a loop:
#     /loop 5m /dispatch
# or directly:
#     .claude/scripts/dispatch.sh            # one tick
#     .claude/scripts/dispatch.sh --dry-run  # reconcile + show, launch nothing
#
# The human controls readiness: a card only gets picked up once it's in the
# **Todo** column. Park things in **Backlog** until you want them built.
#
# Load per-repo board config (written by .claude/setup.sh) so this workflow
# points at YOUR GitHub account/repo/Project. Env vars already set win; the
# hardcoded defaults below are only the last-resort fallback. See
# .claude/config.sh.example.
__cfg_root="$(git rev-parse --show-toplevel 2>/dev/null)"
[ -n "$__cfg_root" ] && [ -f "$__cfg_root/.claude/config.sh" ] && . "$__cfg_root/.claude/config.sh"

# ---- config (override via env) ----------------------------------------
OWNER="${DISPATCH_OWNER:-pgebheim}"
REPO="${DISPATCH_REPO:-pgebheim/be-agentic}"
PROJECT="${DISPATCH_PROJECT:-1}"
MAX_CONCURRENT="${DISPATCH_MAX:-2}"
# Implementers run unattended, so they need a non-interactive permission mode.
# There is NO default — you must opt in explicitly by setting DISPATCH_PERMS,
# because it governs whether spawned sessions can run git/gh/cargo without
# your approval. Unset => the dispatcher reconciles the board but launches
# nothing (effectively dry-run for dispatch). Set it to a mode you're
# comfortable with, e.g.:
#   DISPATCH_PERMS=acceptEdits        # auto-accept edits, still prompts on Bash
#   DISPATCH_PERMS=bypassPermissions  # fully hands-off (no prompts at all)
PERMISSION_MODE="${DISPATCH_PERMS:-}"
MODEL="${DISPATCH_MODEL:-}"
# -----------------------------------------------------------------------

set -uo pipefail
ROOT="$(git rev-parse --show-toplevel)"
DDIR="$ROOT/.claude/dispatch"
mkdir -p "$DDIR"
# --plan-json: read-only mode. Reconciles NOTHING and launches NOTHING; it
# computes the same plan as a tick and emits it as a single JSON object on
# stdout (human notes go to stderr). This is the decision source consumed by
# the `dispatch-drain` workflow, which owns mutation + (in-process) launching.
DRY=0; JSON=0
case "${1:-}" in
  --dry-run)   DRY=1 ;;
  --plan-json) JSON=1; DRY=1 ;;
esac

# In --plan-json mode keep stdout pure JSON by routing notes to stderr.
note() { if [ "$JSON" = 1 ]; then printf '%s\n' "$*" >&2; else printf '%s\n' "$*"; fi; }

# --- discover Status field + option ids (resilient to id changes) -------
read -r FIELD_ID OPT_JSON < <(
  gh api graphql -f query='query($o:String!,$n:Int!){user(login:$o){projectV2(number:$n){field(name:"Status"){... on ProjectV2SingleSelectField{id options{id name}}}}}}' \
    -f o="$OWNER" -F n="$PROJECT" \
    --jq '.data.user.projectV2.field | .id + " " + (.options|map(.name+"="+.id)|join(","))'
)
opt() { echo "$OPT_JSON" | tr ',' '\n' | awk -F= -v k="$1" '$1==k{print $2}'; }
S_BACKLOG=$(opt Backlog); S_TODO=$(opt Todo); S_INPROG=$(opt "In Progress")
S_REVIEW=$(opt "In Review"); S_DONE=$(opt Done)
PROJECT_ID="$(gh api graphql -f query='query($o:String!,$n:Int!){user(login:$o){projectV2(number:$n){id}}}' -f o="$OWNER" -F n="$PROJECT" --jq '.data.user.projectV2.id')"

setstatus() { # itemid optionid
  [ -z "$2" ] && return 0
  gh project item-edit --id "$1" --project-id "$PROJECT_ID" --field-id "$FIELD_ID" --single-select-option-id "$2" >/dev/null 2>&1
}

# --- pull ground truth --------------------------------------------------
ITEMS_JSON="$(gh project item-list "$PROJECT" --owner "$OWNER" --limit 100 --format json)"
ISSUES_JSON="$(gh issue list --repo "$REPO" --state all --limit 200 --json number,state,title,labels,body)"
PRS_JSON="$(gh pr list --repo "$REPO" --state open --limit 100 --json number,headRefName,isDraft)"

# liveness of a dispatched implementer
alive() { local lf="$DDIR/$1.lock"; [ -f "$lf" ] && kill -0 "$(cat "$lf" 2>/dev/null)" 2>/dev/null; }

# --- compute plan in python, emit shell directives ----------------------
PLAN="$(python3 - "$ITEMS_JSON" "$ISSUES_JSON" "$PRS_JSON" <<'PY'
import sys, json, re
items = json.loads(sys.argv[1])["items"]
issues = {i["number"]: i for i in json.loads(sys.argv[2])}
prs = json.loads(sys.argv[3])

# open PR per issue, matched by feat/<n>- or fix/<n>- head branch
pr_for = {}
for p in prs:
    m = re.match(r'(?:feat|fix)/(\d+)-', p.get("headRefName",""))
    if m: pr_for[int(m.group(1))] = p

def labels(n): return {l["name"] for l in issues.get(n,{}).get("labels",[])}
def deps(n):
    # capture "#N" refs after a "Depends on" marker, whether inline
    # ("Depends on: #5") or on following lines ("## Depends on\n#5"),
    # stopping at the next blank line or markdown heading.
    body = issues.get(n,{}).get("body") or ""
    m = re.search(r'depends on', body, re.I)
    if not m: return []
    seg = re.split(r'\n\s*\n|\n#{1,6}\s', body[m.end():], 1)[0]
    return [int(x) for x in re.findall(r'#(\d+)', seg)]
def closed(n): return issues.get(n,{}).get("state","").lower()=="closed"

for it in items:
    n = it.get("content",{}).get("number")
    if n is None: continue
    status = it.get("status")
    print(f"ITEM\t{it['id']}\t{n}\t{status}\t{','.join(sorted(labels(n)))}\t{int(closed(n))}\t{int(n in pr_for)}\t{','.join(map(str,deps(n)))}")
PY
)"

# --- reconcile + collect ready -----------------------------------------
declare -a READY
declare -a J_RECON J_READY J_HOLD   # JSON records (used only in --plan-json)
running=0
note "── dispatch tick ($([ $DRY = 1 ] && echo DRY-RUN || echo live)) ── repo $REPO project #$PROJECT"

# Issue numbers whose feat/<n>- branch exists = "coding has started". Used as a
# BACKSTOP only: the skills (/implement) own the In Progress transition, but a
# headless agent that skips its set-status call still gets the card moved here.
CODING=" $(git -C "$ROOT" for-each-ref --format='%(refname:short)' refs/heads 2>/dev/null \
  | sed -nE 's#^(feat|fix)/([0-9]+)-.*#\2#p' | sort -u | tr '\n' ' ') "

while IFS=$'\t' read -r tag itemid num status lbls isclosed haspr depcsv; do
  [ "$tag" = "ITEM" ] || continue
  islive=0; alive "$num" && islive=1
  [ "$islive" = 1 ] && running=$((running+1))
  coding=0; case "$CODING" in *" $num "*) coding=1;; esac

  # reconcile from truth (don't fight the human's Backlog/Todo choice)
  want=""
  if [ "$isclosed" = 1 ]; then want="$S_DONE"
  elif [ "$haspr" = 1 ]; then want="$S_REVIEW"
  elif [ "$islive" = 1 ] || [ "$coding" = 1 ]; then want="$S_INPROG"
  fi
  if [ -n "$want" ]; then
    cur="$status"
    case "$want" in
      "$S_DONE") cs=Done;; "$S_REVIEW") cs="In Review";; "$S_INPROG") cs="In Progress";;
    esac
    if [ "$cur" != "$cs" ]; then
      [ $DRY = 0 ] && setstatus "$itemid" "$want"
      note "  reconcile #$num: $cur -> $cs"
      J_RECON+=("{\"num\":$num,\"from\":\"$cur\",\"to\":\"$cs\"}")
    fi
    # clean dead locks
    if [ "$islive" = 0 ] && [ -f "$DDIR/$num.lock" ]; then rm -f "$DDIR/$num.lock"; fi
    continue
  fi

  # candidate for dispatch: in Todo, open, a sprint or epic (not a child feature)
  case ",$lbls," in *",sprint,"*|*",epic,"*) kind=ok;; *) kind=no;; esac
  if [ "$status" = "Todo" ] && [ "$isclosed" = 0 ] && [ "$haspr" = 0 ] && [ "$islive" = 0 ] && [ "$kind" = ok ]; then
    # all deps closed?
    ready=1
    if [ -n "$depcsv" ]; then
      IFS=',' read -ra ds <<<"$depcsv"
      for d in "${ds[@]}"; do
        st="$(echo "$ISSUES_JSON" | python3 -c "import sys,json;print(next((i['state'].lower() for i in json.load(sys.stdin) if i['number']==$d),'open'))")"
        [ "$st" = "closed" ] || { ready=0; break; }
      done
    fi
    if [ "$ready" = 1 ]; then
      isepic=no; case ",$lbls," in *",epic,"*) isepic=yes;; esac
      if [ "$isepic" = yes ] && [ -n "$(git ls-remote --heads origin "epic/$num-*" 2>/dev/null)" ]; then
        # someone already ran /epic start <n> by hand — don't double-dispatch
        note "  skip #$num: integration branch already exists (started by hand?)"
      else
        READY+=("$itemid|$num|$isepic")
        J_READY+=("{\"num\":$num,\"itemid\":\"$itemid\",\"epic\":$([ "$isepic" = yes ] && echo true || echo false)}")
      fi
    else
      note "  hold #$num: waiting on deps ($depcsv)"
      J_HOLD+=("{\"num\":$num,\"deps\":\"$depcsv\"}")
    fi
  fi
done <<<"$PLAN"

# --- read-only plan output (consumed by the dispatch-drain workflow) ----
if [ "$JSON" = 1 ]; then
  jr="$(IFS=,; echo "${J_RECON[*]:-}")"
  jy="$(IFS=,; echo "${J_READY[*]:-}")"
  jh="$(IFS=,; echo "${J_HOLD[*]:-}")"
  printf '{"running":%d,"cap":%d,"reconcile":[%s],"ready":[%s],"holds":[%s]}\n' \
    "$running" "$MAX_CONCURRENT" "$jr" "$jy" "$jh"
  exit 0
fi

# --- dispatch up to the concurrency cap --------------------------------
note "  running: $running / cap $MAX_CONCURRENT   ready: ${#READY[@]}"
for entry in "${READY[@]:-}"; do
  [ -z "$entry" ] && continue
  [ "$running" -ge "$MAX_CONCURRENT" ] && { note "  cap reached — ${#READY[@]} ready card(s) wait for a free slot"; break; }
  IFS='|' read -r itemid num isepic <<<"$entry"
  if [ "$isepic" = yes ]; then
    prompt="/epic start $num if it has no integration branch yet, then /epic run $num. Implement and merge each child into the integration branch. Do NOT run /epic finish — a human reviews the squash-to-main. Report the integration branch and per-child outcomes."
    label="epic #$num (start+run)"
  else
    prompt="/implement $num"
    label="ticket #$num"
  fi
  if [ $DRY = 1 ] || [ -z "$PERMISSION_MODE" ]; then
    reason=$([ $DRY = 1 ] && echo "dry-run" || echo "DISPATCH_PERMS unset — set it to enable launching")
    note "  WOULD dispatch $label  ($reason)  ->  $DDIR/$num.log"
    running=$((running+1)); continue
  fi
  setstatus "$itemid" "$S_INPROG"
  gh issue edit "$num" --repo "$REPO" --add-label in-progress >/dev/null 2>&1
  # stream-json so the log carries live reasoning/tool-calls (--verbose is
  # required with -p + stream-json). `/inspect <n>` formats it; you can also
  # `tail -f $DDIR/$num.log | jq` directly.
  ( cd "$ROOT" && nohup claude -p "$prompt" \
      --permission-mode "$PERMISSION_MODE" ${MODEL:+--model "$MODEL"} --add-dir "$ROOT" \
      --verbose --output-format stream-json </dev/null \
      >"$DDIR/$num.log" 2>&1 & echo $! >"$DDIR/$num.lock" )
  note "  DISPATCHED $label  (pid $(cat "$DDIR/$num.lock"))  ->  /inspect $num  (or tail -f $DDIR/$num.log)"
  running=$((running+1))
done
note "── tick done ──"
