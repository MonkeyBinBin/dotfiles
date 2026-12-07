#!/bin/zsh
# Dispatch a batch of hc children and show them in the parent's Herdr space.
#
# Usage: run.sh [--cwd DIR] NAME TEMPLATE TASK [NAME TEMPLATE TASK ...]
#
# Placement:
#   - parent's tab holds at most 2 panes: if it fits, children split beside the parent
#   - otherwise the whole batch goes to tabs named "派工 $HC_TERMINAL_ID", max 3 panes each,
#     filling existing ones first, then new tabs created with tab.new --focus false, spread evenly
#   - parent's tab unknown (not listed in the window): delegate tabs
#   - parent confirmed to have no Herdr space: children run hidden (warned)
# Waits until every child is in its tab before removing tab.new's placeholder shell,
# so the next batch counts panes correctly. Do not run two batches of one parent in parallel.
# Then evens out pane widths (rebalance.sh) of destination tabs that are on screen; background
# tabs keep Herdr's halving layout because pane.resize cannot reach them.
#
# Output: one line per child: "<name> <address|FAILED|UNKNOWN> <tab name|hidden|->".
# Exit: 0 all fine; 1 no child started; 3 partial failure (see stderr); 130 interrupted.

setopt no_unset pipe_fail

PARENT_MAX=2
TAB_MAX=3
WAIT_SECS=30

failed=0
names=() templates=() tasks=()
dest=()       # tab id per child ("" = hidden)
addrs=()      # hc address per child
state=()      # per child: "" (not tried) | started | unknown (hc run ok, reply unreadable) | failed
placeholders=()
undelivered=()
typeset -A tname   # tab id -> tab name

warn() { print -u2 -- "run.sh: $*"; failed=1; }

# Window layout as JSON; fails when herdr-app cannot answer
win() {
  local out
  out=$(herdr-app ls 2>/dev/null) && jq -e '.spaces | type == "array"' >/dev/null 2>&1 <<<"$out" || return 1
  print -r -- "$out"
}
win_retry() { local i; for i in {1..5}; do win && return 0; sleep 0.5; done; return 1; }
# Tab id holding terminal $2 in layout $1
tab_in() { jq -r --arg t "$2" 'first(.spaces[].tabs[] | select(any(.terminals[]; .terminal==$t)) | .id) // empty' <<<"$1"; }

# Remove placeholders judged on the current layout: kill when a child of this batch is
# in its tab, or when none can still arrive (an emptied tab closes itself); keep otherwise.
cleanup() {
  (( ${#placeholders} )) || return 0
  local w ph tid i present pending
  if ! w=$(win_retry); then warn "cannot read the Herdr window; placeholders left: $placeholders"; placeholders=(); return; fi
  for ph in $placeholders; do
    tid=$(tab_in "$w" "$ph"); [[ -n $tid ]] || continue   # already gone
    present=0 pending=0
    for (( i = 1; i <= ${#state}; i++ )); do
      [[ ${dest[i]:-} == $tid ]] || continue
      case ${state[i]} in
        started) [[ $(tab_in "$w" "${addrs[i]}") == $tid ]] && present=1 || pending=1 ;;
        unknown) pending=1 ;;
      esac
    done
    if (( present || ! pending )); then
      { hc kill "$ph" && hc rm "$ph"; } >/dev/null 2>&1 || warn "cannot remove placeholder $ph"
    else
      warn "kept placeholder $ph (children of its tab have not arrived)"
    fi
  done
  placeholders=()
}

report() {
  local i a t
  for (( i = 1; i <= ${#names}; i++ )); do
    case ${state[i]:-} in
      started) a=${addrs[i]} ;; unknown) a=UNKNOWN ;; *) a=FAILED ;;
    esac
    if [[ ${state[i]:-} == (started|unknown) ]]; then
      t=hidden; [[ -n ${dest[i]:-} ]] && t=${tname[${dest[i]}]:-?}
    else
      t=-
    fi
    print -- "${names[i]} $a $t"
  done
}

die() { print -u2 -- "run.sh: $*"; cleanup; report; exit 1; }
trap 'print -u2 "run.sh: interrupted"; cleanup; report; exit 130' INT TERM

# --- arguments
cwd=$PWD
if [[ ${1:-} == --cwd ]]; then
  (( $# >= 2 )) || die "--cwd needs a directory"
  [[ -d $2 ]] || die "--cwd: not a directory: $2"
  cwd=$(cd -P -- "$2" && pwd -P) || die "--cwd: cannot resolve $2"
  shift 2
fi
(( $# > 0 && $# % 3 == 0 )) || die "usage: run.sh [--cwd DIR] NAME TEMPLATE TASK [...]"
me=${HC_TERMINAL_ID:-}; [[ -n $me ]] || die "HC_TERMINAL_ID is not set"
command -v jq >/dev/null || die "jq not found"
while (( $# )); do names+=$1; templates+=$2; tasks+=$3; shift 3; done
n=${#names}

# --- parent location: the window is the source of truth, the space label only a fallback
sp= ptb= pcount=0
w=$(win) || die "cannot read the Herdr window (herdr-app ls failed)"
loc=$(jq -r --arg t "$me" \
  'first(.spaces[] as $s | $s.tabs[] | select(any(.terminals[]; .terminal==$t)) | "\($s.id) \(.id) \(.terminals|length) \(.name)") // empty' <<<"$w")
if [[ -n $loc ]]; then
  read sp ptb pcount pname <<<"$loc"; tname[$ptb]=$pname
else
  j=$(hc get --json "$me") || die "hc get $me failed"
  jq -e --arg me "$me" '.address == $me' >/dev/null 2>&1 <<<"$j" || die "unexpected hc get reply for $me: $j"
  sp=$(jq -r '.labels["herdr.space"] // ""' <<<"$j")
fi

# --- allocate
if [[ -z $sp ]]; then
  print -u2 "run.sh: parent has no Herdr space; children will be hidden"
  for i in {1..$n}; do dest+=""; done
elif [[ -n $ptb ]] && (( pcount + n <= PARENT_MAX )); then
  for i in {1..$n}; do dest+=$ptb; done
else
  left=$n
  for line in ${(f)"$(jq -r --arg sp "$sp" --arg nm "派工 $me" \
      '.spaces[] | select(.id==$sp) | .tabs[] | select(.name==$nm) | "\(.id) \(.terminals|length)"' <<<"$w")"}; do
    [[ -n $line ]] || continue
    read tid cnt <<<"$line"; tname[$tid]="派工 $me"
    while (( left > 0 && cnt < TAB_MAX )); do dest+=$tid; (( cnt++, left-- )); done
  done
  if (( left > 0 )); then
    k=$(( (left + TAB_MAX - 1) / TAB_MAX ))
    for j in {1..$k}; do
      out=$(herdr-app do tab.new --space "$sp" --name "派工 $me" --folder "$cwd" --focus false) || die "tab.new failed: $out"
      ph=$(jq -r '.terminal // empty' <<<"$out" 2>/dev/null); [[ -n $ph ]] && placeholders+=$ph
      tid=$(jq -er .tab <<<"$out" 2>/dev/null) && [[ -n $ph ]] || die "tab.new returned: $out"
      tname[$tid]="派工 $me"
      share=$(( left / (k - j + 1) + (left % (k - j + 1) > 0 ? 1 : 0) ))
      for s in {1..$share}; do dest+=$tid; done
      (( left -= share ))
    done
  fi
fi

# --- start children (stdout is the JSON reply; stderr is kept apart)
errf=$(mktemp -t run-sh) || die "mktemp failed"
for i in {1..$n}; do addrs+=""; state+=""; done
for i in {1..$n}; do
  labels=()
  [[ -n $sp ]] && labels+="--label=herdr.space=$sp"
  [[ -n ${dest[i]} ]] && labels+="--label=herdr.tab=${dest[i]}"
  out=$(hc run --bg --json --name "${names[i]}" --cwd "$cwd" $labels "${templates[i]}" "${tasks[i]}" 2>$errf); rc=$?
  err=$(<$errf)
  if a=$(jq -er '.address // empty' <<<"$out" 2>/dev/null); then
    addrs[i]=$a; state[i]=started
    [[ -n $err ]] && print -u2 -- "run.sh: ${names[i]}: $err"
    jq -e '.first_message.sent == false' >/dev/null 2>&1 <<<"$out" \
      && { undelivered+=$a; warn "${names[i]} ($a): task NOT delivered: $(jq -c .first_message <<<"$out"); hc read $a"; }
  elif (( rc == 0 )); then
    state[i]=unknown
    warn "${names[i]}: hc run succeeded but its reply is unreadable; check hc ls before retrying: $out $err"
  else
    state[i]=failed
    warn "hc run ${names[i]} failed: ${err:-$out}"
  fi
done
rm -f "$errf"

# --- wait until each child is shown in its tab
deadline=$(( SECONDS + WAIT_SECS ))
for i in {1..$n}; do
  [[ ${state[i]} == started && -n ${dest[i]} ]] || continue
  while :; do
    w=$(win) && [[ $(tab_in "$w" "${addrs[i]}") == ${dest[i]} ]] && break
    (( SECONDS < deadline )) || { warn "${names[i]} (${addrs[i]}) not in its tab after ${WAIT_SECS}s"; break; }
    sleep 0.5
  done
done

cleanup

# --- even out pane widths of destination tabs on screen (Herdr halves the last pane per
# adoption; pane.resize cannot reach a background tab, which rebalance.sh skips with 2 and the
# Herdr mod picks up when it shows; 3 means that mod already has the tab)
for tid in ${(u)dest}; do
  [[ -n $tid ]] || continue
  "${0:A:h}/rebalance.sh" "$tid"
  (( $? == 1 )) && print -u2 "run.sh: could not even out the panes of ${tname[$tid]:-$tid}; layout left as is"
done

# --- late delivery check (a launch reply can predate a failed send)
for i in {1..$n}; do
  [[ ${state[i]} == started ]] && (( ! ${undelivered[(Ie)${addrs[i]}]} )) || continue
  if j=$(hc get --json "${addrs[i]}" 2>/dev/null); then
    jq -e '.first_message.sent == false' >/dev/null 2>&1 <<<"$j" \
      && warn "${names[i]} (${addrs[i]}): task NOT delivered (dialog on screen?); hc read ${addrs[i]}"
  else
    warn "${names[i]} (${addrs[i]}): cannot check delivery (hc get failed)"
  fi
done

report
(( ${state[(I)(started|unknown)]} )) || exit 1
(( failed )) && exit 3
exit 0
