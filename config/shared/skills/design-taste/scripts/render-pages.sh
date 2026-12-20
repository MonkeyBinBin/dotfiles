#!/usr/bin/env bash
# Render a multi-page document (report, resume, deck) page by page for visual self-review,
# and print it to PDF to check the real page count and paper size.
# Usage: render-pages.sh <file.html> <out-dir> [WIDTHxHEIGHT]   (default 794x1123: A4 portrait)
#   PAGE_SELECTOR  CSS selector for one page (default .page)
#   NO_PDF=1       skip the PDF print
# Writes <out-dir>/page-1.png ... page-N.png and <out-dir>/<name>.pdf.
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "usage: $(basename "$0") <file.html> <out-dir> [WIDTHxHEIGHT]" >&2
  exit 2
fi
html=$1
outdir=$2
size=${3:-794x1123}
sel=${PAGE_SELECTOR:-.page}
[[ -f "$html" ]] || { echo "FAIL no such file: $html" >&2; exit 1; }
[[ "$size" =~ ^[0-9]+x[0-9]+$ ]] || { echo "FAIL size must be WIDTHxHEIGHT: $size" >&2; exit 2; }
command -v python3 >/dev/null || { echo "FAIL needs python3" >&2; exit 1; }

here=$(cd "$(dirname "$0")" && pwd)
dir=$(cd "$(dirname "$html")" && pwd)
base=$(basename "$html" .html)
mkdir -p "$outdir"
outdir=$(cd "$outdir" && pwd)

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

# Page copies sit next to the source so relative fonts, images and CSS still resolve.
tmps=()
profile=$(mktemp -d)
cleanup() { rm -rf "$profile"; (( ${#tmps[@]} )) && rm -f "${tmps[@]}"; true; }
trap cleanup EXIT

# Inject a script that keeps only page <index> (or, with index -1, records the page count).
inject() {  # inject <index> <dest>
  python3 - "$html" "$2" "$sel" "$1" <<'PY'
import json, sys
src, dest, sel, idx = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
doc = open(src, encoding="utf-8").read()
js = """<script>(function(){
var pages=document.querySelectorAll(%s), idx=%d;
if(idx<0){var m=document.createElement('meta');m.name='rp-count';m.content=pages.length;document.head.appendChild(m);return;}
var s=document.createElement('style');
s.textContent='html,body{margin:0!important;padding:0!important;min-height:0!important}';
document.head.appendChild(s);
pages.forEach(function(p,i){if(i!==idx){p.style.setProperty('display','none','important');}
else{p.style.setProperty('margin','0','important');p.style.setProperty('box-shadow','none','important');}});
})();</script>""" % (json.dumps(sel), idx)
i = doc.lower().rfind("</body>")
doc = doc[:i] + js + doc[i:] if i >= 0 else doc + js
open(dest, "w", encoding="utf-8").write(doc)
PY
}

count_file="$dir/.rp-$base-count.html"
tmps+=("$count_file")
inject -1 "$count_file"
n=$("$chrome" --headless=new --disable-gpu --no-first-run --user-data-dir="$profile" \
  --virtual-time-budget=3000 --dump-dom "file://$count_file" 2>/dev/null \
  | sed -n 's/.*name="rp-count" content="\([0-9]*\)".*/\1/p' | head -1)
[[ -n "$n" && "$n" -gt 0 ]] || { echo "FAIL no pages match selector: $sel" >&2; exit 1; }

for (( i = 0; i < n; i++ )); do
  f="$dir/.rp-$base-$((i + 1)).html"
  tmps+=("$f")
  inject "$i" "$f"
  "$here/render.sh" "$f" "$outdir/page-$((i + 1)).png" "$size" >/dev/null
  echo "OK $outdir/page-$((i + 1)).png"
done

if [[ "${NO_PDF:-}" != 1 ]]; then
  pdf="$outdir/$base.pdf"
  "$chrome" --headless=new --disable-gpu --no-first-run --user-data-dir="$profile" \
    --no-pdf-header-footer --virtual-time-budget=6000 \
    --print-to-pdf="$pdf" "file://$dir/$base.html" >/dev/null 2>&1 || true
  [[ -s "$pdf" ]] || { echo "FAIL PDF not written: $pdf" >&2; exit 1; }
  python3 - "$pdf" "$n" <<'PY'
import re, sys
data = open(sys.argv[1], "rb").read()
pages = len(re.findall(rb"/Type\s*/Page[^s]", data))
boxes = sorted({tuple(round(float(v)) for v in m.split()[2:4])
                for m in re.findall(rb"/MediaBox\s*\[([^\]]*)\]", data)})
size = ", ".join(f"{w}x{h}pt" for w, h in boxes)
note = "" if pages == int(sys.argv[2]) else f"  WARN expected {sys.argv[2]} pages: check break-after and overflow"
print(f"OK {sys.argv[1]} {pages} pages, {size} (A4 is 595x842pt){note}")
PY
fi
