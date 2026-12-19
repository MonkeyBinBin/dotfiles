"""Verify a generated image and write a preview.

Usage: verify.py OUT.png bg|deco RATIO PREVIEW.png
Prints "out=… size=WxH alpha=… preview=… [warn=…]"; exits 1 when unusable.
deco: requires real transparency; normalizes a near-opaque body (max alpha
240-254, typical of Codex cutouts) to fully opaque, and writes a light/dark
composite preview. bg: warns when the aspect ratio is off by more than 2%.
"""
import sys

from PIL import Image


def main() -> int:
    out, kind, ratio, preview = sys.argv[1:5]
    im = Image.open(out)
    w, h = im.size
    warns = []

    if ratio:
        rw, rh = (float(x) for x in ratio.split(":"))
        if abs((w / h) / (rw / rh) - 1) > 0.02:
            warns.append(f"ratio {w}x{h} != {ratio}")

    has_alpha = "A" in im.getbands() or "transparency" in im.info
    if kind == "bg":
        im.convert("RGB").resize((w * 600 // h, 600)).save(preview)
        alpha = "yes" if has_alpha else "no"
    else:
        if not has_alpha:
            print(f"out={out} size={w}x{h} alpha=no (deco needs transparency)")
            return 1
        im = im.convert("RGBA")
        a = im.getchannel("A")
        hist = a.histogram()
        clear = hist[0] / (w * h)
        if clear < 0.05:
            print(f"out={out} size={w}x{h} alpha=yes clear={clear:.1%} (no real cutout)")
            return 1
        hi = max(v for v, n in enumerate(hist) if n)
        if 240 <= hi < 255:
            a = a.point([min(255, round(v * 255 / hi)) for v in range(256)])
            im.putalpha(a)
            im.save(out)
            warns.append(f"alpha normalized from max {hi}")
        alpha = f"yes clear={clear:.0%}"
        sheet = Image.new("RGB", (w * 2, h))
        for i, color in enumerate([(255, 255, 255), (30, 34, 48)]):
            bg = Image.new("RGBA", (w, h), color + (255,))
            sheet.paste(Image.alpha_composite(bg, im).convert("RGB"), (i * w, 0))
        sheet.thumbnail((1600, 800))
        sheet.save(preview)

    line = f"out={out} size={w}x{h} alpha={alpha} preview={preview}"
    if warns:
        line += " warn=" + "; ".join(warns)
    print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
