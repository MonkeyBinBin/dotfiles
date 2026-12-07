#!/bin/zsh
# Even out the widths of the panes of a Herdr tab laid out as one row.
#
# Usage: rebalance.sh TAB_ID
#
# Herdr adopts each labelled terminal by halving the last pane, so a tab of 3 children
# ends up around 75/12/12 once the placeholder is gone. pane.resize only works on a
# tab that is on screen, so this does nothing for background tabs; the dispatch Herdr mod
# (config/herdr-app/kit/rebalance.js) runs it when such a tab shows.
#
# Exit: 0 balanced or nothing to do; 1 error; 2 tab not on screen (try again when it shows);
#       3 another run has the tab (try again shortly).

setopt no_unset pipe_fail
zmodload zsh/system || exit 1

tab=${1:-}; [[ -n $tab ]] || { print -u2 "usage: rebalance.sh TAB_ID"; exit 1; }
command -v jq >/dev/null || { print -u2 "rebalance.sh: jq not found"; exit 1; }

nap() { perl -e 'select(undef, undef, undef, $ARGV[0])' "$1"; }
cols() { hc get --json "$1" 2>/dev/null | jq -er '.cols'; }
rows() { hc get --json "$1" 2>/dev/null | jq -er '.rows'; }

# One run per tab: run.sh and the Herdr mods (kit/rebalance.js) can fire on the same tab. A kernel
# lock, so a run that dies (even killed) frees it; the other run may still end with 2, so busy is 3.
lock=${TMPDIR:-/tmp}/herdr-rebalance-$tab.lock
: >>"$lock" 2>/dev/null || { print -u2 "rebalance.sh: cannot create $lock"; exit 1; }
zsystem flock -t 0 -f lockfd "$lock" 2>/dev/null || exit 3

shown() { [[ $(herdr-app status 2>/dev/null | jq -r '.tab // empty') == $tab ]]; }
shown || exit 2

w=$(herdr-app ls 2>/dev/null) || { print -u2 "rebalance.sh: herdr-app ls failed"; exit 1; }
terms=(${(f)"$(jq -r --arg t "$tab" '.spaces[].tabs[] | select(.id==$t) | .terminals[].terminal' <<<"$w")"})
panes=(${(f)"$(jq -r --arg t "$tab" '.spaces[].tabs[] | select(.id==$t) | .terminals[].pane' <<<"$w")"})
k=${#terms}
(( k >= 2 )) || exit 0

# Wait for the layout to settle (a just-removed placeholder hands its width over late)
prev=
for i in {1..8}; do
  cur=(); for t in $terms; do cur+=$(cols "$t") || { print -u2 "rebalance.sh: cannot read $t"; exit 1; }; done
  [[ "$cur" == "$prev" ]] && break
  prev="$cur"; nap 0.4
done

# Only a single row: every pane as tall as the first
r1=$(rows "${terms[1]}") || exit 1
for t in ${terms[2,-1]}; do
  [[ $(rows "$t") == $r1 ]] || { print -u2 "rebalance.sh: tab $tab is not a single row; left as is"; exit 0; }
done

typeset -F ppc=8   # logical px per column; refined from each move
for round in {1..4}; do
  c=(); total=0
  for t in $terms; do c+=$(cols "$t") || { print -u2 "rebalance.sh: cannot read $t"; exit 1; }; (( total += c[-1] )); done
  base=$(( total / k )) rem=$(( total % k )) moved_any=0
  for (( i = 1; i < k; i++ )); do
    target=$(( base + (i <= rem ? 1 : 0) ))
    now=$(cols "${terms[i]}") || exit 1
    d=$(( target - now ))
    (( d == 0 || (round > 1 && d * d <= 1) )) && continue
    px=$(( (d < 0 ? -d : d) * ppc + 0.5 )); px=${px%%.*}
    (( px > 0 )) || continue
    # Move the border between pane i and i+1. pane.resize pushes the pane's border on that
    # side outward (an edge pane, lacking one, moves its other border): so grow pane i to
    # the right, or grow pane i+1 to the left.
    if (( d > 0 )); then p=${panes[i]} dir=right; else p=${panes[i+1]} dir=left; fi
    out=$(herdr-app do pane.resize --pane "$p" --direction $dir --px $px 2>&1) \
      && ! jq -e '.error' >/dev/null 2>&1 <<<"$out" \
      || { shown || exit 2; print -u2 "rebalance.sh: pane.resize $p $dir failed: $out"; exit 1; }
    after=$now
    for j in {1..10}; do nap 0.2; after=$(cols "${terms[i]}") || exit 1; (( after != now )) && break; done
    moved=$(( after > now ? after - now : now - after ))
    if (( moved > 0 )); then
      moved_any=1
      # Clamped moves (a neighbour at its minimum) would skew the estimate: keep it plausible
      typeset -F est=$(( px / (moved * 1.0) ))
      (( est >= 4 && est <= 20 )) && ppc=$est
    fi
  done
  (( moved_any )) || break
done
exit 0
