#!/usr/bin/env bash
# Generate one design image (full-bleed background or transparent decoration)
# through Codex or Antigravity (agy) on their subscription logins, then verify it.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  cat >&2 <<'EOF'
Usage: gen.sh --kind bg|deco --out PATH.png [options] PROMPT

  --kind bg|deco        bg: opaque full-bleed background; deco: transparent cutout
  --out PATH.png        destination file (directory is created if missing)
  --ratio W:H           aspect ratio (bg defaults to 16:9; deco optional)
  --style TEXT          shared style tokens, identical for every image of a set
  --provider codex|agy  first provider to try (default: codex)
  --no-fallback         do not try the other provider when the first fails
  --force               overwrite an existing --out file

Prints one line: "OK provider=… out=… size=… alpha=… preview=…" or "FAIL …".
EOF
  exit 2
}

kind="" out="" ratio="" style="" provider="codex" fallback=1 force=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --kind) kind="${2:-}"; shift 2 ;;
    --out) out="${2:-}"; shift 2 ;;
    --ratio) ratio="${2:-}"; shift 2 ;;
    --style) style="${2:-}"; shift 2 ;;
    --provider) provider="${2:-}"; shift 2 ;;
    --no-fallback) fallback=0; shift ;;
    --force) force=1; shift ;;
    -h|--help) usage ;;
    --) shift; break ;;
    -*) echo "unknown option: $1" >&2; usage ;;
    *) break ;;
  esac
done
prompt="${1:-}"
[[ -n "$prompt" && -n "$out" ]] || usage
case "$kind" in
  bg) ratio="${ratio:-16:9}" ;;
  deco) ;;
  *) usage ;;
esac
case "$provider" in codex|agy) ;; *) usage ;; esac
[[ "$out" == *.png ]] || { echo "--out must end with .png" >&2; exit 2; }

mkdir -p "$(dirname "$out")"
dir="$(cd "$(dirname "$out")" && pwd)"
name="$(basename "$out")"
out="$dir/$name"
if [[ -e "$out" && $force -eq 0 ]]; then
  echo "refusing to overwrite $out (pass --force)" >&2
  exit 2
fi

work="${TMPDIR:-/tmp}/image-assets-$(id -u)"
mkdir -p -m 700 "$work"
if [[ -L "$work" || ! -d "$work" || ! -O "$work" ]]; then
  echo "refusing to use $work: not a private directory owned by $(id -un)" >&2
  exit 2
fi
chmod 700 "$work"
stamp="$(date +%Y%m%d-%H%M%S)-$$"

# --- prompt ---------------------------------------------------------------
crop_note=""
if [[ "$kind" == bg ]]; then
  crop_note="; center-crop to exactly ${ratio}"
  constraints="Generate one full-bleed background image for a presentation or page layout. Aspect ratio exactly ${ratio}. Keep calm, low-detail areas where headline text can sit. No text, letters, numbers, logos, UI or watermarks."
else
  constraints="Generate one isolated decorative element as a cutout asset. TRANSPARENT background with a real alpha channel: fully transparent pixels outside the silhouette and inside every opening. Leave clear margin on every side. No backdrop, floor, cast shadow, shadow plate, glow, bloom, halo, haze, text, letters, logos or extra objects.${ratio:+ Canvas aspect ratio ${ratio}.}"
fi
full_prompt="${constraints}
${style:+Style: ${style}
}Subject: ${prompt}

Delivery: save the final PNG exactly as ./${name} in the current directory (convert it if the generator returns another format${crop_note}). Do not crop or resize a cutout. Do not create, modify or delete any other file in this directory. Reply with only the absolute path."

# --- providers -------------------------------------------------------------
# Both run through an interactive login zsh so nvm (loaded in .zshrc) is on PATH.
# Each attempt runs in a throwaway directory: Codex's workspace-write sandbox and
# agy's --sandbox both confine writes there, and only a verified PNG is moved to --out.
run_codex() {
  zsh -lic 'cd "$1" && exec codex exec --skip-git-repo-check --sandbox workspace-write "$2" </dev/null' \
    gen-codex "$1" "\$imagegen ${full_prompt}"
}

run_agy() {
  zsh -lic 'cd "$1" && exec agy --sandbox --dangerously-skip-permissions --output-format json --print-timeout 300s -p "$2" </dev/null' \
    gen-agy "$1" "Use your image generation tool. ${full_prompt}"
}

attempt() {
  local p="$1" log="$work/${name%.png}-$1-$stamp.log" tmp result
  tmp="$(mktemp -d "$work/run-$p-XXXXXX")"
  if "run_$p" "$tmp" >"$log" 2>&1 && [[ -s "$tmp/$name" ]]; then
    if result="$(python3 -I "$SCRIPT_DIR/verify.py" "$tmp/$name" "$kind" "${ratio:-}" "$work/${name%.png}-preview-$stamp.png")"; then
      mv -f "$tmp/$name" "$out"
      rm -rf "$tmp"
      echo "OK provider=$p ${result/$tmp\/$name/$out}"
      return 0
    fi
    echo "verify failed ($p): $result; log=$log" >&2
    mv "$tmp/$name" "$work/${name%.png}-rejected-$p-$stamp.png"
  else
    echo "generation failed ($p); log=$log" >&2
  fi
  rm -rf "$tmp"
  return 1
}

attempt "$provider" && exit 0
if [[ $fallback -eq 1 ]]; then
  other=$([[ "$provider" == codex ]] && echo agy || echo codex)
  attempt "$other" && exit 0
fi
echo "FAIL out=$out logs=$work/${name%.png}-*-$stamp.log"
exit 1
