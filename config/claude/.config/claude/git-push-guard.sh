#!/bin/sh
# PreToolUse hook on Bash: asks before a `git push` that deletes a remote ref with a colon refspec,
# e.g. `git push origin :feature` or `git push origin +:feature`.
#
# A permission rule can't express this: any pattern ending in `:*` is read as the legacy prefix syntax.
# `--delete` / `-d` are covered by ask rules in settings.json instead.
#
# Prints nothing (no opinion) unless the command matches. Never fails the tool call.

command -v jq >/dev/null 2>&1 || exit 0

cmd=$(jq -r '.tool_input.command // empty' 2>/dev/null)
[ -n "$cmd" ] || exit 0

# git [-C dir | -c k=v ...] push ... <arg starting with ":" or "+:">, within one command segment
if printf '%s\n' "$cmd" | grep -Eq 'git([[:space:]]+-[Cc][[:space:]]+[^[:space:]]+)*[[:space:]]+push([[:space:]]+[^;&|[:space:]]+)*[[:space:]]+\+?:[^[:space:]]'; then
  jq -n '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "ask",
      permissionDecisionReason: "git push with a colon refspec deletes a remote branch"
    }
  }'
fi
exit 0
