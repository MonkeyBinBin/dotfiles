"""Build the tide-plate poster: simulate a spring/neap tide for 8-24 Jan 2027,
pick the daytime high tide for each guided session, and inject SVG + rows into template.html.
The tide is a simplified M2 + spring/neap model for illustration, not a real prediction."""
import math
from pathlib import Path

HERE = Path(__file__).parent

# Chart geometry (poster px)
X0, X1 = 104, 1290
Y_TOP, Y_BASE = 1110, 1370       # HMAX maps to Y_TOP, 0 m to Y_BASE
DAY0, DAYS = 8, 17               # Jan 8 .. Jan 24
HMAX = 3.2
M2 = 12.42                       # hours
SPRING = 1.6 * 24                # first spring-tide peak, hours after Jan 8 00:00
SN = 14.765 * 24                 # spring-neap cycle, hours
T0 = 31.83                       # a high tide on Jan 9 07:50
WEEKDAY = {d: "五六日一二三四"[(d - 1) % 7] for d in range(1, 32)}  # 2027-01-01 is a Friday
SESSIONS = [9, 10, 16, 17, 23, 24]
MOON = {8: "new", 22: "full"}


def height(t):
    amp = 1.0 + 0.45 * math.cos(2 * math.pi * (t - SPRING) / SN)
    return 1.45 + amp * math.cos(2 * math.pi * (t - T0) / M2)


def x_of(t):
    return X0 + (X1 - X0) * t / (DAYS * 24)


def y_of(h):
    return Y_BASE - (Y_BASE - Y_TOP) * h / HMAX


def tide_svg():
    pts = [(x_of(t / 6), y_of(height(t / 6))) for t in range(0, DAYS * 24 * 6 + 1)]
    line = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in pts)
    area = line + f" L{X1},{Y_BASE} L{X0},{Y_BASE} Z"
    out = [f'<path class="water" d="{area}"/>']
    # metre gridlines
    for h in (1, 2, 3):
        y = y_of(h)
        out.append(f'<line class="grid" x1="{X0}" x2="{X1}" y1="{y:.1f}" y2="{y:.1f}"/>')
        out.append(f'<text class="axis" x="{X1 + 10}" y="{y + 6:.1f}">{h} m</text>')
    out.append(f'<path class="tide" d="{line}"/>')
    out.append(f'<line class="base" x1="{X0}" x2="{X1}" y1="{Y_BASE}" y2="{Y_BASE}"/>')
    # day ticks and labels
    for i in range(DAYS + 1):
        x = x_of(i * 24)
        out.append(f'<line class="tick" x1="{x:.1f}" x2="{x:.1f}" y1="{Y_BASE}" y2="{Y_BASE + 10}"/>')
    for i in range(DAYS):
        d = DAY0 + i
        x = x_of(i * 24 + 12)
        wk = WEEKDAY[d]
        cls = "day we" if wk in "六日" else "day"
        out.append(f'<text class="{cls}" x="{x:.1f}" y="{Y_BASE + 36}">{d}</text>')
        out.append(f'<text class="{cls} wk" x="{x:.1f}" y="{Y_BASE + 62}">{wk}</text>')
        if d in MOON:
            cy = Y_TOP - 48
            cls = "moon-new" if MOON[d] == "new" else "moon-full"
            out.append(f'<circle class="{cls}" cx="{x:.1f}" cy="{cy}" r="10"/>')
            word = "朔" if MOON[d] == "new" else "望"
            out.append(f'<text class="phase" x="{x + 20:.1f}" y="{cy + 8}">{word}<tspan class="moon-label">　前後是</tspan>大潮</text>')
    x = x_of((16.5 - DAY0) * 24)
    out.append(f'<text class="phase mid" x="{x:.1f}" y="{Y_TOP - 40}">小潮</text>')
    return "\n".join(out)


def sessions():
    rows, marks = [], []
    for n, d in enumerate(SESSIONS, 1):
        base = (d - DAY0) * 24
        k = math.ceil((base + 6 - T0) / M2)
        t = T0 + k * M2
        assert base + 6 <= t <= base + 16, d
        h = height(t)
        hh, mm = divmod(round((t - base) * 60), 60)
        meet_h, meet_m = divmod(hh * 60 + mm - 60, 60)
        best = h >= 2.6
        x, y = x_of(t), y_of(h)
        cls = "mark best" if best else "mark"
        marks.append(f'<circle class="{cls}" cx="{x:.1f}" cy="{y:.1f}" r="10"/>')
        marks.append(f'<text class="mark-label" x="{x:.1f}" y="{y - 22:.1f}">{hh:02d}:{mm:02d}</text>')
        dot = '<span class="dot best"></span>' if best else '<span class="dot"></span>'
        rows.append(
            f'<tr><td>{dot}{n:02d}</td><td class="date">1/{d}<small>（{WEEKDAY[d]}）</small></td>'
            f'<td>{hh:02d}:{mm:02d}</td><td>{h:.1f} m</td><td>{meet_h:02d}:{meet_m:02d}</td></tr>'
        )
        print(f"1/{d} high {hh:02d}:{mm:02d} {h:.2f} m {'best' if best else ''}")
    return "\n".join(marks), "\n".join(rows)


# Spoonbill placement and field-mark pins (fractions of the 1176x1338 image)
BIRD = dict(left=470, top=392, w=880, iw=1176, ih=1338)
PINS = [  # (n, fx, fy, dx, dy) -> point on the bird, pin offset
    (1, 0.218, 0.098, -136, -4),
    (2, 0.060, 0.365, -10, 90),
    (3, 0.445, 0.080, 90, 10),
    (4, 0.515, 0.740, 90, -30),
]


def bird_css():
    h = BIRD["w"] * BIRD["ih"] / BIRD["iw"]
    return f'.bird{{left:{BIRD["left"]}px;top:{BIRD["top"]}px;width:{BIRD["w"]}px;height:{h:.0f}px}}'


def leaders():
    h = BIRD["w"] * BIRD["ih"] / BIRD["iw"]
    out = []
    for n, fx, fy, dx, dy in PINS:
        x = BIRD["left"] + fx * BIRD["w"]
        y = BIRD["top"] + fy * h
        px, py = x + dx, y + dy
        out.append(f'<line class="leader" x1="{x:.0f}" y1="{y:.0f}" x2="{px:.0f}" y2="{py:.0f}"/>')
        out.append(f'<circle class="leader-end" cx="{x:.0f}" cy="{y:.0f}" r="3"/>')
        out.append(f'<circle class="pin" cx="{px:.0f}" cy="{py:.0f}" r="18"/>')
        out.append(f'<text class="pin-n" x="{px:.0f}" y="{py + 8:.0f}">{n}</text>')
    return "\n".join(out)


marks, rows = sessions()
html = (HERE / "template.html").read_text()
html = html.replace("<!--TIDE-->", tide_svg() + "\n" + marks).replace("<!--ROWS-->", rows)
html = html.replace("<!--LEADERS-->", leaders()).replace("/*BIRD*/", bird_css())
(HERE / "index.html").write_text(html)
print("wrote index.html")
