#!/usr/bin/env python3
"""Build index.html: a two-page A4 resume styled as an IC datasheet.
All SVG coordinates are computed here so the page needs no runtime JS."""
from pathlib import Path

INK = "#18181B"
MUTED = "#66645E"
HAIR = "#CBC7BD"
PANEL = "#ECEAE4"
PANEL2 = "#E2DFD7"
ACCENT = "#EE5A1B"
CAT = {
    "A": ("#2F6DB5", "介面核心", "UI CORE"),
    "B": ("#24875F", "效能與品質", "QUALITY"),
    "C": ("#B8336F", "平台與交付", "PLATFORM"),
    "D": ("#6650C4", "AI 工作流", "AI WORKFLOW"),
}

# ---------- P1: measurement table ----------
ROWS = [
    # name, condition, before, after, unit, change, higher_is_better
    ("部署頻率", "主產品線，每日平均", 0.5, 12, "次/日", "×24", True),
    ("LCP p75", "結帳頁，行動 4G", 4.2, 1.6, "s", "−62%", False),
    ("CI 時間 p50", "monorepo 全量建置", 18, 6, "min", "−67%", False),
    ("首屏 JS", "gzip 後", 480, 190, "KB", "−60%", False),
    ("回滾時間", "feature flag 關閉", 40, 3, "min", "−93%", False),
    ("PR 週期", "開啟到合併，中位數", 2.6, 1.6, "天", "−38%", False),
    ("新人上手", "到第一個合併的 PR", 15, 4, "天", "−73%", False),
]


def fmt(v):
    return f"{v:g}"


def bars(before, after):
    w, h = 120, 14
    m = max(before, after)
    bw, aw = before / m * w, after / m * w
    return (
        f'<svg class="mbar" width="{w}" height="{h}" viewBox="0 0 {w} {h}" aria-hidden="true">'
        f'<rect x="0" y="1" width="{bw:.1f}" height="5" rx="2.5" fill="{HAIR}"/>'
        f'<rect x="0" y="8" width="{max(aw, 3):.1f}" height="5" rx="2.5" fill="{INK}"/></svg>'
    )


def table():
    out = []
    for name, cond, b, a, unit, chg, _ in ROWS:
        out.append(
            f"<tr><th>{name}</th><td class='cond'>{cond}</td>"
            f"<td class='num dim'>{fmt(b)}</td><td class='num'>{fmt(a)}</td>"
            f"<td class='unit'>{unit}</td><td>{bars(b, a)}</td><td class='num chg'>{chg}</td></tr>"
        )
    return "\n".join(out)


# ---------- P2: pin configuration ----------
PINS = [  # pin number -> (label, category)
    (1, "TypeScript", "A"), (2, "React · Next.js", "A"), (3, "Vue 3", "A"), (4, "CSS · Design Tokens", "A"),
    (5, "a11y · WCAG 2.2", "B"), (6, "Core Web Vitals", "B"), (7, "Playwright", "B"), (8, "Vitest · Testing Lib", "B"),
    (9, "Turborepo · pnpm", "C"), (10, "Vite · Rspack", "C"), (11, "GitHub Actions", "C"), (12, "Feature flags", "C"),
    (13, "Claude Code · Codex", "D"), (14, "MCP servers", "D"), (15, "Agent workflow", "D"), (16, "Prompt · Evals", "D"),
]


def chip_svg():
    W, H = 440, 280
    bx0, bx1, by0, by1 = 160, 280, 10, 270
    step, y0 = 31, 32
    s = [f'<svg viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="技能接腳圖">']
    # body
    s.append(f'<rect x="{bx0}" y="{by0}" width="{bx1-bx0}" height="{by1-by0}" rx="10" fill="{INK}"/>')
    cx = (bx0 + bx1) / 2
    s.append(f'<path d="M{cx-14},{by0} a14,14 0 0 0 28,0" fill="{PANEL}"/>')
    s.append(f'<circle cx="{bx0+30}" cy="{by0+12}" r="4" fill="{PANEL}"/>')
    cy = (by0 + by1) / 2
    s.append(
        f'<text x="{cx}" y="{cy}" transform="rotate(-90 {cx} {cy})" text-anchor="middle" '
        f'class="chip-name" fill="{PANEL}">LYA–10</text>'
    )
    s.append(
        f'<text x="{cx+26}" y="{cy}" transform="rotate(-90 {cx+26} {cy})" text-anchor="middle" '
        f'class="chip-sub" fill="#A9A69D">DIP-16 · TPE · 2015–2026</text>'
    )
    for num, label, cat in PINS:
        col = CAT[cat][0]
        if num <= 8:  # left side, top to bottom
            y = y0 + (num - 1) * step
            s.append(f'<rect x="{bx0-22}" y="{y-6}" width="22" height="12" rx="3" fill="{col}"/>')
            s.append(f'<text x="{bx0+8}" y="{y+3.5}" class="pin-no" fill="#A9A69D">{num}</text>')
            s.append(f'<text x="{bx0-30}" y="{y+4.5}" text-anchor="end" class="pin-label">{label}</text>')
        else:  # right side, bottom to top (counterclockwise)
            y = y0 + (16 - num) * step
            s.append(f'<rect x="{bx1}" y="{y-6}" width="22" height="12" rx="3" fill="{col}"/>')
            s.append(f'<text x="{bx1-8}" y="{y+3.5}" text-anchor="end" class="pin-no" fill="#A9A69D">{num}</text>')
            s.append(f'<text x="{bx1+30}" y="{y+4.5}" class="pin-label">{label}</text>')
    s.append("</svg>")
    return "\n".join(s)


def legend():
    years = {"A": "10 年", "B": "7 年", "C": "5 年", "D": "3 年"}
    pins = {"A": "PIN 1–4", "B": "PIN 5–8", "C": "PIN 9–12", "D": "PIN 13–16"}
    desc = {
        "A": "元件 API 設計、型別安全的資料層、設計系統 token 化",
        "B": "效能預算進 CI、可及性稽核、E2E 測試金字塔",
        "C": "monorepo、漸進式部署、旗標控管與快速回滾",
        "D": "把 coding agent 接進 review、測試與遷移流程",
    }
    out = []
    for k, (col, zh, en) in CAT.items():
        out.append(
            f'<li><span class="sw" style="background:{col}"></span>'
            f'<div><p class="lg-h">{zh}<span class="mono">{pins[k]} · {years[k]}</span></p>'
            f'<p class="lg-d">{desc[k]}</p></div></li>'
        )
    return "\n".join(out)


# ---------- P2: timing diagram ----------
T0, T1 = 2015.0, 2027.0
PX0, PX1 = 112, 662


def tx(t):
    return PX0 + (t - T0) / (T1 - T0) * (PX1 - PX0)


def bus(y, h, segs, fill):
    """WaveDrom-style bus lane: hi-Z line outside, hexagon data segments inside."""
    s = []
    mid = y + h / 2
    first, last = tx(segs[0][0]), tx(segs[-1][1])
    s.append(f'<line x1="{PX0}" y1="{mid}" x2="{first}" y2="{mid}" stroke="{HAIR}" stroke-width="1.5" stroke-dasharray="2 3"/>')
    if last < PX1 - 1:
        s.append(f'<line x1="{last}" y1="{mid}" x2="{PX1}" y2="{mid}" stroke="{HAIR}" stroke-width="1.5" stroke-dasharray="2 3"/>')
    e = 4
    for a, b, label in segs:
        xa, xb = tx(a), tx(b)
        open_end = b >= T1 - 0.05
        right = f"L{xb},{y} L{xb},{y+h}" if open_end else f"L{xb-e},{y} L{xb},{mid} L{xb-e},{y+h}"
        s.append(
            f'<path d="M{xa},{mid} L{xa+e},{y} {right} L{xa+e},{y+h} Z" fill="{fill}" stroke="{INK}" stroke-width="1.2"/>'
        )
        s.append(f'<text x="{(xa+xb)/2}" y="{mid+4}" text-anchor="middle" class="bus-t">{label}</text>')
    return "\n".join(s)


def timing_svg():
    W, H = 666, 214
    s = [f'<svg viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="經歷時序圖">']
    # year grid + clock
    lane_h, top = 22, 10
    for yr in range(2015, 2028):
        x = tx(yr)
        s.append(f'<line x1="{x}" y1="{top}" x2="{x}" y2="{H-22}" stroke="{HAIR}" stroke-width="0.8"/>')
        if yr < 2027:
            s.append(f'<text x="{x + (tx(yr+1)-x)/2}" y="{H-8}" text-anchor="middle" class="tick">{yr}</text>')
    # clock lane
    d, hi, lo = [], top + 2, top + 18
    for yr in range(2015, 2027):
        xa, xm, xb = tx(yr), tx(yr + 0.5), tx(yr + 1)
        d.append(f"M{xa},{lo} L{xa},{hi} L{xm},{hi} L{xm},{lo} L{xb},{lo}")
    s.append(f'<path d="{" ".join(d)}" fill="none" stroke="{MUTED}" stroke-width="1.2"/>')
    s.append(f'<text x="0" y="{top+14}" class="lane">CLK</text><text x="34" y="{top+14}" class="lane-z">年</text>')

    lanes = [
        ("WHALE", "鯨魚電商", [(2015.55, 2017.6, "前端工程師"), (2017.6, 2019.25, "資深前端")]),
        ("ISLE", "島嶼支付", [(2019.3, 2021.0, "資深前端"), (2021.0, 2022.5, "Tech Lead")]),
        ("NWND", "北風雲", [(2022.55, T1, "前端平台 Lead · 帶 7 人")]),
    ]
    y = top + 30
    for code, zh, segs in lanes:
        s.append(f'<text x="0" y="{y+15}" class="lane">{code}</text><text x="0" y="{y+28}" class="lane-z">{zh}</text>')
        s.append(bus(y, lane_h, segs, "#FFFFFF"))
        y += lane_h + 12
    # AI enable signal
    col = CAT["D"][0]
    hi, lo = y, y + lane_h
    xr = tx(2024.2)
    s.append(f'<text x="0" y="{y+15}" class="lane">AI_EN</text><text x="0" y="{y+28}" class="lane-z">AI 導入</text>')
    s.append(
        f'<path d="M{PX0},{lo} L{xr-3},{lo} L{xr+3},{hi} L{PX1},{hi}" fill="none" stroke="{col}" stroke-width="2"/>'
    )
    s.append(f'<rect x="{xr+3}" y="{hi}" width="{PX1-xr-3}" height="{lane_h}" fill="{col}" opacity=".12"/>')
    s.append(f'<text x="{xr+10}" y="{hi+15}" class="bus-t" fill="{col}">agent 進日常流程</text>')
    # application-note markers
    marks = [(2021.4, "02"), (2023.3, "01"), (2024.2, "03")]
    for t, n in marks:
        x = tx(t)
        s.append(f'<line x1="{x}" y1="{top+30}" x2="{x}" y2="{lo+4}" stroke="{INK}" stroke-width="1" stroke-dasharray="3 3"/>')
        s.append(f'<rect x="{x-17}" y="{lo+6}" width="34" height="15" rx="7.5" fill="{INK}"/>')
        s.append(f'<text x="{x}" y="{lo+16.5}" text-anchor="middle" class="mk">AN{n}</text>')
    s.append("</svg>")
    return "\n".join(s)


HTML = Path(__file__).with_name("template.html").read_text(encoding="utf-8")
html = (
    HTML.replace("{{TABLE}}", table())
    .replace("{{CHIP}}", chip_svg())
    .replace("{{LEGEND}}", legend())
    .replace("{{TIMING}}", timing_svg())
    .replace("{{ACCENT}}", ACCENT)
)
Path(__file__).with_name("index.html").write_text(html, encoding="utf-8")
print("wrote index.html")
