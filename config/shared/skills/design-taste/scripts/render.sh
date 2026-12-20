#!/usr/bin/env bash
# Screenshot a local HTML file (or an http(s) URL) with headless Chrome for visual self-review.
# Usage: render.sh <file.html|url> <out.png> [WIDTHxHEIGHT]   (default 1920x1080)
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "usage: $(basename "$0") <file.html|url> <out.png> [WIDTHxHEIGHT]" >&2
  exit 2
fi

html=$1
out=$2
size=${3:-1920x1080}

if [[ "$html" =~ ^https?:// ]]; then
  is_url=1
else
  is_url=0
  [[ -f "$html" ]] || { echo "FAIL no such file: $html" >&2; exit 1; }
fi
[[ "$size" =~ ^([0-9]+)x([0-9]+)$ ]] || { echo "FAIL size must be WIDTHxHEIGHT: $size" >&2; exit 2; }
w=${BASH_REMATCH[1]}
h=${BASH_REMATCH[2]}

chrome=${CHROME:-}
if [[ -z "$chrome" ]]; then
  for c in \
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
    "/Applications/Chromium.app/Contents/MacOS/Chromium" \
    "$(command -v google-chrome 2>/dev/null || true)" \
    "$(command -v chromium 2>/dev/null || true)"; do
    [[ -n "$c" && -x "$c" ]] && { chrome=$c; break; }
  done
fi
[[ -n "$chrome" ]] || { echo "FAIL Chrome not found; set CHROME=/path/to/chrome" >&2; exit 1; }

mkdir -p "$(dirname "$out")"
abs_out=$(cd "$(dirname "$out")" && pwd)/$(basename "$out")
profile=$(mktemp -d)
trap 'rm -rf "$profile"' EXIT

# Headless Chrome will not lay out a window narrower than ~500px, so phone widths
# render the page inside an iframe of the exact width, centred, then crop the middle of the shot back down.
min_w=500
if (( is_url )); then
  target=$html
else
  target="file://$(cd "$(dirname "$html")" && pwd)/$(basename "$html")"
fi
win_w=$w
if (( w < min_w )); then
  win_w=$min_w
  wrapper="$profile/wrap.html"
  printf '<!DOCTYPE html><html><body style="margin:0"><iframe src="%s" style="border:0;display:block;margin:0 auto;width:%dpx;height:%dpx"></iframe></body></html>' \
    "$target" "$w" "$h" > "$wrapper"
  target="file://$wrapper"
fi

# virtual-time-budget lets webfonts load and entry animations finish before the shot.
# Some live sites never go network-idle, so Chrome would hang: kill it after RENDER_TIMEOUT seconds.
"$chrome" --headless=new --disable-gpu --hide-scrollbars --no-first-run \
  --user-data-dir="$profile" --force-device-scale-factor=1 \
  --window-size="$win_w,$h" --virtual-time-budget=6000 \
  --screenshot="$abs_out" "$target" >/dev/null 2>&1 &
pid=$!
limit=${RENDER_TIMEOUT:-45}
for (( i = 0; i < limit * 2; i++ )); do
  kill -0 "$pid" 2>/dev/null || break
  sleep 0.5
done
if kill -0 "$pid" 2>/dev/null; then
  kill "$pid" 2>/dev/null || true
  sleep 1
  kill -9 "$pid" 2>/dev/null || true
  [[ -s "$abs_out" ]] || { echo "FAIL timed out after ${limit}s: $html" >&2; exit 1; }
fi
wait "$pid" 2>/dev/null || true

[[ -s "$abs_out" ]] || { echo "FAIL no screenshot written: $abs_out" >&2; exit 1; }

if (( w < min_w )); then
  sips -c "$h" "$w" "$abs_out" >/dev/null 2>&1 \
    || { echo "FAIL could not crop to ${w}px (needs macOS sips)" >&2; exit 1; }
fi
echo "OK $abs_out ${w}x${h}"
