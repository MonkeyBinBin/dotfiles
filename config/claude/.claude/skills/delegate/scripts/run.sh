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
#
# Output: one line per child: "<name> <address|FAILED> <tab name|hidden|->".
# Exit: 0 all fine; 1 nothing started (bad args, window/metadata query failed, tab.new failed);
#       3 partial failure (a child did not start, its task was not delivered, or it never reached its tab).

setopt no_unset pipe_fail

PARENT_MAX=2
TAB_MAX=3
WAIT_SECS=30

placeholders=()
drop_placeholders() { local p; for p in $placeholders; do hc kill "$p" >/dev/null 2>&1; hc rm "$p" >/dev/null 2>&1; done; placeholders=(); }
die() { print -u2 -- "run.sh: $*"; drop_placeholders; exit 1; }
warn() { print -u2 -- "run.sh: $*"; failed=1; }

cwd=$PWD
if [[ ${1:-} == --cwd ]]; then
  (( $# >= 2 )) || die "--cwd needs a directory"
  cwd=${2:A}; shift 2
  [[ -d $cwd ]] || die "--cwd: not a directory: $cwd"
fi
(( $# > 0 && $# % 3 == 0 )) || die "usage: run.sh [--cwd DIR] NAME TEMPLATE TASK [...]"
me=${HC_TERMINAL_ID:-}; [[ -n $me ]] || die "HC_TERMINAL_ID is not set"
command -v jq >/dev/null || die "jq not found"

names=() templates=() tasks=()
while (( $# )); do names+=$1; templates+=$2; tasks+=$3; shift 3; done
n=${#names}
failed=0

# Window layout as JSON; fails when herdr-app cannot answer
win() {
  local out
  out=$(herdr-app ls 2>/dev/null) && jq -e '.spaces | type == "array"' >/dev/null 2>&1 <<<"$out" || return 1
  print -r -- "$out"
}
# "<space> <tab> <pane count>" of the tab holding terminal $1; empty if not shown; fails if the window can't be read
where() {
  local w; w=$(win) || return 1
  jq -r --arg t "$1" \
    'first(.spaces[] as $s | $s.tabs[] | select(any(.terminals[]; .terminal==$t)) | "\($s.id) \(.id) \(.terminals|length)") // empty' <<<"$w"
}
tabname() { win | jq -r --arg id "$1" 'first(.spaces[].tabs[] | select(.id==$id) | .name) // "?"'; }

# --- parent location: the window is the source of truth, the space label only a fallback
sp= ptb= pcount=0
loc=$(where "$me") || die "cannot read the Herdr window (herdr-app ls failed)"
if [[ -n $loc ]]; then
  read sp ptb pcount <<<"$loc"
else
  j=$(hc get --json "$me") || die "hc get $me failed"
  sp=$(jq -er '.labels["herdr.space"] // ""' <<<"$j") || die "cannot parse hc get $me"
fi

# --- allocate: dest[i] = tab id for child i ("" = hidden)
dest=()
trap 'die "interrupted"' INT TERM
if [[ -z $sp ]]; then
  print -u2 "run.sh: parent has no Herdr space; children will be hidden"
  for i in {1..$n}; do dest+=""; done
elif [[ -n $ptb ]] && (( pcount + n <= PARENT_MAX )); then
  for i in {1..$n}; do dest+=$ptb; done
else
  left=$n
  w=$(win) || die "cannot read the Herdr window (herdr-app ls failed)"
  for line in ${(f)"$(jq -r --arg sp "$sp" --arg nm "派工 $me" \
      '.spaces[] | select(.id==$sp) | .tabs[] | select(.name==$nm) | "\(.id) \(.terminals|length)"' <<<"$w")"}; do
    [[ -n $line ]] || continue
    read tid cnt <<<"$line"
    while (( left > 0 && cnt < TAB_MAX )); do dest+=$tid; (( cnt++, left-- )); done
  done
  if (( left > 0 )); then
    k=$(( (left + TAB_MAX - 1) / TAB_MAX ))
    for j in {1..$k}; do
      out=$(herdr-app do tab.new --space "$sp" --name "派工 $me" --folder "$cwd" --focus false) || die "tab.new failed: $out"
      ph=$(jq -r '.terminal // empty' <<<"$out" 2>/dev/null); [[ -n $ph ]] && placeholders+=$ph
      tid=$(jq -er .tab <<<"$out" 2>/dev/null) && [[ -n $ph ]] || die "tab.new returned: $out"
      share=$(( left / (k - j + 1) + (left % (k - j + 1) > 0 ? 1 : 0) ))
      for s in {1..$share}; do dest+=$tid; done
      (( left -= share ))
    done
  fi
fi
trap - INT TERM

# --- start children
addrs=() undelivered=()
for i in {1..$n}; do
  labels=()
  [[ -n $sp ]] && labels+="--label=herdr.space=$sp"
  [[ -n ${dest[i]} ]] && labels+="--label=herdr.tab=${dest[i]}"
  if out=$(hc run --bg --json --name "${names[i]}" --cwd "$cwd" $labels "${templates[i]}" "${tasks[i]}" 2>&1) \
      && a=$(jq -er .address <<<"$out" 2>/dev/null); then
    addrs+=$a
    [[ $(jq -r '.first_message.sent // "unknown"' <<<"$out") == false ]] \
      && { undelivered+=$a; warn "${names[i]} ($a): task NOT delivered: $(jq -c .first_message <<<"$out"); hc read $a"; }
  else
    warn "hc run ${names[i]} failed: $out"; addrs+=""
  fi
done

# --- wait until each child is shown in its tab
deadline=$(( SECONDS + WAIT_SECS ))
for i in {1..$n}; do
  [[ -n ${addrs[i]} && -n ${dest[i]} ]] || continue
  while :; do
    got=$(where "${addrs[i]}") || got=   # transient window errors: retry
    [[ ${got[(w)2]:-} == ${dest[i]} ]] && break
    (( SECONDS < deadline )) || { warn "${names[i]} (${addrs[i]}) not in its tab after ${WAIT_SECS}s"; break; }
    sleep 0.5
  done
done

# --- remove placeholders, judged on the current layout
w=$(win) || w='{"spaces":[]}'
for ph in $placeholders; do
  tid=$(jq -r --arg t "$ph" 'first(.spaces[].tabs[] | select(any(.terminals[]; .terminal==$t)) | .id) // empty' <<<"$w" 2>/dev/null)
  present=0 pending=0
  for i in {1..$n}; do
    [[ -n ${addrs[i]} && ${dest[i]} == $tid ]] || continue
    if jq -e --arg id "$tid" --arg t "${addrs[i]}" \
        'any(.spaces[].tabs[] | select(.id==$id) | .terminals[]; .terminal==$t)' >/dev/null 2>&1 <<<"$w"; then
      present=1
    else
      pending=1
    fi
  done
  if [[ -z $tid ]]; then
    print -u2 "run.sh: placeholder $ph not found in the window; left as is"
  elif (( present || ! pending )); then
    # a child is in, or no child of this batch is coming: an emptied tab closes itself
    hc kill "$ph" >/dev/null; hc rm "$ph" >/dev/null
  else
    print -u2 "run.sh: kept placeholder $ph (children of its tab have not arrived)"
  fi
done

# --- late delivery check
for i in {1..$n}; do
  [[ -n ${addrs[i]} && ${undelivered[(Ie)${addrs[i]}]} == 0 ]] || continue
  [[ $(hc get --json "${addrs[i]}" 2>/dev/null | jq -r '.first_message.sent // "unknown"') == false ]] \
    && warn "${names[i]} (${addrs[i]}): task NOT delivered (dialog on screen?); hc read ${addrs[i]}"
done

for i in {1..$n}; do
  t=hidden; [[ -n ${dest[i]} ]] && t=$(tabname "${dest[i]}"); [[ -n ${addrs[i]} ]] || t=-
  print -- "${names[i]} ${addrs[i]:-FAILED} $t"
done
(( failed )) && exit 3
exit 0
