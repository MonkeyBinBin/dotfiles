#!/bin/zsh
# Dispatch a batch of hc children and show them in the parent's Herdr space.
#
# Usage: run.sh [--cwd DIR] NAME TEMPLATE TASK [NAME TEMPLATE TASK ...]
#
# Placement:
#   - parent's tab holds at most 2 panes: if it fits, children split beside the parent
#   - otherwise the whole batch goes to tabs named "派工 $HC_TERMINAL_ID", max 3 panes each,
#     filling existing ones first, then new tabs created with tab.new --focus false, spread evenly
#   - parent not in any Herdr space: children run hidden (warned)
# Waits until every child is in its tab before removing tab.new's placeholder shell,
# so the next batch counts panes correctly.
# Output: one line per child: "<name> <address> <tab name>".

setopt no_unset pipe_fail

PARENT_MAX=2
TAB_MAX=3
WAIT_SECS=30

die() { print -u2 -- "run.sh: $*"; exit 1; }

cwd=$PWD
if [[ ${1:-} == --cwd ]]; then cwd=$2; shift 2; fi
(( $# > 0 && $# % 3 == 0 )) || die "usage: run.sh [--cwd DIR] NAME TEMPLATE TASK [...]"
me=${HC_TERMINAL_ID:-}; [[ -n $me ]] || die "HC_TERMINAL_ID is not set"
command -v jq >/dev/null || die "jq not found"

names=() templates=() tasks=()
while (( $# )); do names+=$1; templates+=$2; tasks+=$3; shift 3; done
n=${#names}

win() { herdr-app ls 2>/dev/null || print '{"spaces":[]}'; }
# "<space> <tab> <pane count>" of the tab holding terminal $1, empty if none
where() {
  win | jq -r --arg t "$1" \
    'first(.spaces[] as $s | $s.tabs[] | select(any(.terminals[]; .terminal==$t)) | "\($s.id) \(.id) \(.terminals|length)") // empty'
}
tabname() { win | jq -r --arg id "$1" 'first(.spaces[].tabs[] | select(.id==$id) | .name) // "?"'; }

# Parent location: the window is the source of truth; labels are only a fallback.
sp= ptb= pcount=0
loc=$(where "$me")
if [[ -n $loc ]]; then
  read sp ptb pcount <<<"$loc"
else
  sp=$(hc get --json "$me" | jq -r '.labels["herdr.space"] // empty')
fi

# Allocate: dest[i] = tab id for child i ("" = hidden)
dest=() placeholders=()
if [[ -z $sp ]]; then
  print -u2 "run.sh: parent is not in a Herdr space; children will be hidden"
  for i in {1..$n}; do dest+=""; done
elif [[ -n $ptb ]] && (( pcount + n <= PARENT_MAX )); then
  for i in {1..$n}; do dest+=$ptb; done
else
  left=$n
  # fill existing delegate tabs of this parent
  for line in ${(f)"$(win | jq -r --arg sp "$sp" --arg nm "派工 $me" \
      '.spaces[] | select(.id==$sp) | .tabs[] | select(.name==$nm) | "\(.id) \(.terminals|length)"')"}; do
    [[ -n $line ]] || continue
    read tid cnt <<<"$line"
    while (( left > 0 && cnt < TAB_MAX )); do dest+=$tid; (( cnt++, left-- )); done
  done
  # spread the rest evenly over new tabs
  if (( left > 0 )); then
    k=$(( (left + TAB_MAX - 1) / TAB_MAX ))
    for j in {1..$k}; do
      out=$(herdr-app do tab.new --space "$sp" --name "派工 $me" --folder "$cwd" --focus false) \
        || { for p in $placeholders; do hc kill "$p" >/dev/null; hc rm "$p" >/dev/null; done
             die "tab.new failed: $out"; }
      tid=$(jq -er .tab <<<"$out") && ph=$(jq -er .terminal <<<"$out") || die "tab.new returned: $out"
      placeholders+=$ph
      share=$(( left / (k - j + 1) + (left % (k - j + 1) > 0 ? 1 : 0) ))
      for s in {1..$share}; do dest+=$tid; done
      (( left -= share ))
    done
  fi
fi

# Start children
addrs=()
for i in {1..$n}; do
  labels=()
  [[ -n $sp ]] && labels+="--label=herdr.space=$sp"
  [[ -n ${dest[i]} ]] && labels+="--label=herdr.tab=${dest[i]}"
  if out=$(hc run --bg --json --name "${names[i]}" --cwd "$cwd" $labels "${templates[i]}" "${tasks[i]}"); then
    addrs+=$(jq -r .address <<<"$out")
  else
    print -u2 "run.sh: hc run ${names[i]} failed: $out"; addrs+=""
  fi
done

# Wait until each child is shown in its tab
deadline=$(( SECONDS + WAIT_SECS ))
typeset -A arrived  # tab id -> 1 once one of its children is in
for i in {1..$n}; do
  [[ -n ${addrs[i]} && -n ${dest[i]} ]] || continue
  while :; do
    got=$(where "${addrs[i]}")
    [[ ${got[(w)2]:-} == ${dest[i]} ]] && { arrived[${dest[i]}]=1; break; }
    (( SECONDS < deadline )) || { print -u2 "run.sh: ${names[i]} not in its tab after ${WAIT_SECS}s"; break; }
    sleep 0.5
  done
done

# Remove placeholders only from tabs a child reached (an emptied tab closes itself)
for ph in $placeholders; do
  tid=$(where "$ph"); tid=${tid[(w)2]:-}
  if [[ -n $tid && -n ${arrived[$tid]:-} ]]; then
    hc kill "$ph" >/dev/null; hc rm "$ph" >/dev/null
  else
    print -u2 "run.sh: kept placeholder $ph (no child reached its tab)"
  fi
done

for i in {1..$n}; do
  t=hidden; [[ -n ${dest[i]} ]] && t=$(tabname "${dest[i]}")
  print -- "${names[i]} ${addrs[i]:-FAILED} $t"
done
