#!/usr/bin/env python3
"""Build the 4-page A4 report HTML with static SVG charts."""
import pathlib

GREEN = "#00843D"; INK = "#2B2F33"; CTX = "#737A81"; GRID = "#DAD8D2"; BARCTX = "#B4B8BC"; PAPER = "#F7F6F2"; MUTE = "#5C6268"
OUT = pathlib.Path(__file__).with_name("index.html")


def node(n, size=40, fs=17):
    return (f'<span class="node" style="width:{size}px;height:{size}px;font-size:{fs}px">{n}</span>')


# ---------- cover network map ----------
def cover_map():
    W, H = 640, 400
    s = [f'<svg viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="港灣市單車路網示意，六個節點依序連成一條路線">']
    # streets: a loose grid + two diagonals
    for x in range(20, W, 70):
        s.append(f'<line x1="{x}" y1="0" x2="{x+30}" y2="{H}" stroke="{GRID}" stroke-width="1.5"/>')
    for y in range(30, H, 62):
        s.append(f'<line x1="0" y1="{y}" x2="{W}" y2="{y-24}" stroke="{GRID}" stroke-width="1.5"/>')
    # river
    s.append(f'<path d="M0 330 C 140 300, 220 380, 360 340 S 560 270, {W} 300" fill="none" stroke="#C9D8DF" stroke-width="22" stroke-linecap="round"/>')
    pts = [(60, 300), (150, 210), (290, 240), (360, 120), (500, 160), (580, 60)]
    d = "M" + " L".join(f"{x} {y}" for x, y in pts)
    s.append(f'<path d="{d}" fill="none" stroke="{GREEN}" stroke-width="7" stroke-linejoin="round" stroke-linecap="round"/>')
    for i, (x, y) in enumerate(pts, 1):
        s.append(f'<circle cx="{x}" cy="{y}" r="21" fill="{GREEN}" stroke="{PAPER}" stroke-width="4"/>')
        s.append(f'<text x="{x}" y="{y+6.5}" text-anchor="middle" font-family="Overpass" font-weight="800" font-size="18" fill="#fff">{i:02d}</text>')
    s.append("</svg>")
    return "".join(s)


# ---------- line chart: mode share ----------
YEARS = [2021, 2022, 2023, 2024, 2025, 2026]
SERIES = {
    "機車": [52.0, 50.9, 49.2, 47.8, 46.6, 45.4],
    "大眾運輸": [22.9, 23.6, 24.9, 25.6, 26.5, 27.4],
    "汽車": [21.0, 20.9, 20.6, 20.4, 19.5, 18.6],
    "單車": [4.1, 4.6, 5.3, 6.2, 7.4, 8.6],
}


def line_chart():
    W, H = 602, 330
    L, R, T, B = 40, 124, 14, 30
    pw, ph = W - L - R, H - T - B
    ymax = 60
    X = lambda i: L + pw * i / (len(YEARS) - 1)
    Y = lambda v: T + ph * (1 - v / ymax)
    s = [f'<svg viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="2021 到 2026 年各運具通勤分擔率折線圖">']
    for v in range(0, ymax + 1, 20):
        s.append(f'<line x1="{L}" x2="{L+pw}" y1="{Y(v)}" y2="{Y(v)}" stroke="{GRID}" stroke-width="1"/>')
        s.append(f'<text x="{L-10}" y="{Y(v)+4}" text-anchor="end" class="ax">{v}%</text>')
    for i, yr in enumerate(YEARS):
        s.append(f'<text x="{X(i)}" y="{H-8}" text-anchor="middle" class="ax">{yr}</text>')
    for name, vals in SERIES.items():
        hl = name == "單車"
        col = GREEN if hl else CTX
        w = 3 if hl else 2
        d = "M" + " L".join(f"{X(i):.1f} {Y(v):.1f}" for i, v in enumerate(vals))
        s.append(f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>')
        ex, ey = X(len(vals) - 1), Y(vals[-1])
        s.append(f'<circle cx="{ex}" cy="{ey}" r="{5 if hl else 4}" fill="{col}" stroke="{PAPER}" stroke-width="2"/>')
        cls = "lab hl" if hl else "lab"
        s.append(f'<text x="{ex+12}" y="{ey+5}" class="{cls}">{name} {vals[-1]}%</text>')
    # start label for bike
    s.append(f'<text x="{X(0)}" y="{Y(4.1)-12}" text-anchor="start" class="lab hl">4.1%</text>')
    s.append("</svg>")
    return "".join(s)


# ---------- horizontal bar chart ----------
def hbar(rows, aria, W=300, label_w=120, vmax=None, unit="%"):
    bar_h, gap = 20, 18
    H = len(rows) * (bar_h + gap) + 4
    vmax = vmax or max(v for _, v in rows)
    pw = W - label_w - 50
    s = [f'<svg viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="{aria}">']
    s.append(f'<line x1="{label_w}" x2="{label_w}" y1="0" y2="{H-4}" stroke="{INK}" stroke-width="1"/>')
    for i, (name, v) in enumerate(rows):
        y = i * (bar_h + gap) + 2
        w = pw * v / vmax
        s.append(f'<text x="{label_w-10}" y="{y+bar_h/2+5}" text-anchor="end" class="cat">{name}</text>')
        # square at baseline, 4px rounded data-end
        s.append(f'<path d="M{label_w} {y} H{label_w+w-4} Q{label_w+w} {y} {label_w+w} {y+4} V{y+bar_h-4} Q{label_w+w} {y+bar_h} {label_w+w-4} {y+bar_h} H{label_w} Z" fill="{GREEN if i == 0 else BARCTX}"/>')
        s.append(f'<text x="{label_w+w+8}" y="{y+bar_h/2+5}" class="val{" hl" if i == 0 else ""}">{v}{unit}</text>')
    s.append("</svg>")
    return "".join(s)


DISTRICTS = [("海港區", 12.8), ("舊城區", 11.2), ("大學區", 10.5), ("河濱區", 8.1), ("新市鎮", 5.4), ("工業區", 3.2)]
BARRIERS = [("路口沒有專用號誌", 58), ("與機車混流", 51), ("沒有安全停車處", 44), ("夏天太熱", 39), ("下雨", 33)]

FINDINGS = [
    ("8.6%", "騎單車通勤的人，五年翻了一倍", "2021 年是 4.1%；同期機車從 52% 降到 45%。"),
    ("4.2 km", "通勤距離的中位數", "七成騎乘者單趟在 6 公里內，正好是單車最有優勢的距離。"),
    ("41%", "騎乘者是女性", "2021 年只有 29%，是成長最快的族群。"),
    ("58%", "說路口是最大阻礙", "路段有車道還不夠，過路口時沒有專用號誌最讓人卻步。"),
    ("37%", "搭配共享單車轉乘", "最後一哩以捷運站為起點的騎乘，比去年多了 1.6 倍。"),
    ("46%", "雨天只剩不到一半", "下雨時騎乘量掉到晴天的 46%，多數改騎機車。"),
]

RECS = [
    ("路口優先", "在 40 個騎乘量最高的路口加設單車專用號誌與停等區，<br>2027 年先做海港區與舊城區。"),
    ("車道成網", "把現有 18 段分散的單車道接成 6 條連續路線，每條路線用節點編號標示。"),
    ("停得安心", "捷運站周邊 300 公尺內增設 2,000 個有遮蔽的單車停車位。"),
]


def page_head(n):
    return (f'<header class="ph"><span class="sign">港灣市 2026 單車通勤年度報告</span>'
            f'<span class="mono pn">P{n} / 4</span></header>')


def foot(text):
    return f'<footer class="pf mono">{text}</footer>'


p1 = f'''
<section class="page cover">
  {page_head(1)}
  <div class="route" style="top:0;bottom:0"></div>
  <div class="eyebrow mono">ANNUAL CYCLING COMMUTE REPORT · 2026</div>
  <div class="map">{cover_map()}</div>
  <div class="hero">
    <div class="big">8.6<span>%</span></div>
    <div class="big-cap">港灣市民<br>騎單車上班上學</div>
  </div>
  <h1>騎車通勤的人五年翻倍，<br>路口還沒跟上。</h1>
  <p class="byline">港灣市移動觀察室 · 2026 年 12 月 · 第 3 期</p>
  {foot("資料為示意 · 本報告由 design-taste 驗證用產生")}
</section>'''

stations = "".join(
    f'''<div class="station">
      <div class="st-node">{node(f"{i:02d}", 40, 17)}</div>
      <div class="st-num">{num}</div>
      <div class="st-txt"><b>{head}</b><span>{body}</span></div>
    </div>''' for i, (num, head, body) in enumerate(FINDINGS, 1))

p2 = f'''
<section class="page">
  {page_head(2)}
  <div class="route" style="top:0;bottom:0"></div>
  <div class="intro">
    <h2>六個發現</h2>
    <p class="lede">今年 3,214 位市民回答了問卷。<br>騎車的人變多、也變得更多元，<br>但讓人停下來的地方，幾乎都在路口。</p>
  </div>
  <div class="stations">{stations}</div>
  {foot("資料來源：港灣市移動觀察室 2026 通勤調查（示意） · n = 3,214")}
</section>'''

p3 = f'''
<section class="page">
  {page_head(3)}
  <div class="route" style="top:0;bottom:0"></div>
  <div class="chart-block">
    <div class="ch-head">{node("01", 32, 14)}<div><h3>機車、汽車在下滑，單車五年翻倍</h3>
      <p class="sub">各運具通勤分擔率，2021–2026，%</p></div></div>
    {line_chart()}
  </div>
  <div class="two">
    <div class="chart-block">
      <div class="ch-head">{node("04", 32, 14)}<div><h3>最大的阻礙<br>在路口，不在路段</h3>
        <p class="sub">「什麼讓你不想騎車？」可複選，%</p></div></div>
      {hbar(BARRIERS, "騎乘阻礙調查橫條圖", W=320, label_w=128, vmax=64)}
    </div>
    <div class="chart-block">
      <div class="ch-head"><div><h3>海港區騎車比例<br>是工業區的四倍</h3>
        <p class="sub">2026 年各行政區單車通勤分擔率</p></div></div>
      {hbar(DISTRICTS, "各行政區單車通勤分擔率橫條圖", vmax=16)}
    </div>
  </div>
  {foot("資料來源：港灣市移動觀察室 2026 通勤調查（示意） · 節點編號對應 P2 的發現")}
</section>'''

recs = "".join(
    f'''<div class="rec">
      <div class="st-node">{node(chr(0x41 + i), 40, 18)}</div>
      <div><h3>{t}</h3><p>{b}</p></div>
    </div>''' for i, (t, b) in enumerate(RECS))

p4 = f'''
<section class="page">
  {page_head(4)}
  <div class="route" style="top:0;height:640px"></div>
  <div class="intro">
    <h2>三項建議</h2>
    <p class="lede">讓已經在騎的人騎得安心，<br>讓還在觀望的人願意試一次。</p>
  </div>
  <div class="recs">{recs}
    <div class="rec end"><div class="st-node"><span class="node end-node">終</span></div><div><p class="mono endtxt">END OF ROUTE · 2027 年報告見</p></div></div>
  </div>
  <div class="method">
    <h4 class="mono">調查方法</h4>
    <dl>
      <dt>對象</dt><dd>設籍或通勤於港灣市、15 歲以上市民</dd>
      <dt>期間</dt><dd>2026 年 9 月 1 日至 10 月 15 日</dd>
      <dt>方式</dt><dd>線上問卷與 12 個捷運站現場訪問，共 3,214 份有效樣本</dd>
      <dt>加權</dt><dd>依行政區、性別與年齡加權至 2025 年底人口結構</dd>
      <dt>誤差</dt><dd>95% 信賴水準下，抽樣誤差約 ±1.7 個百分點</dd>
    </dl>
    <p class="note">本報告的城市、單位與所有數據皆為虛構，僅用於設計驗證。</p>
  </div>
  {foot("港灣市移動觀察室 · harbour-mobility.example")}
</section>'''

CSS = f'''
:root{{--g:{GREEN};--ink:{INK};--ctx:{CTX};--grid:{GRID};--paper:{PAPER};--mute:{MUTE};
  --zh:"Chocolate Classical Sans",sans-serif;--num:"Overpass",sans-serif;--mono:"Overpass Mono",ui-monospace,monospace}}
*{{box-sizing:border-box;margin:0;padding:0}}
html{{background:#C9CCCF}}
body{{font-family:var(--zh);color:var(--ink);padding:32px 0;display:flex;flex-direction:column;align-items:center;gap:32px}}
@page{{size:A4;margin:0}}
.page{{position:relative;width:794px;height:1123px;overflow:hidden;background:var(--paper);padding:96px 64px 80px 128px;box-shadow:0 2px 14px rgba(0,0,0,.14)}}
.mono{{font-family:var(--mono);letter-spacing:.02em}}
.route{{position:absolute;left:69px;width:6px;background:var(--g)}}
.node{{display:inline-flex;align-items:center;justify-content:center;border-radius:50%;background:var(--g);color:#fff;font-family:var(--num);font-weight:800;line-height:1;padding-top:.12em;box-shadow:0 0 0 4px var(--paper);flex:none}}
.ph{{position:absolute;left:0;right:0;top:0;height:44px;display:flex;justify-content:space-between;align-items:center;padding:0 64px 0 128px;border-bottom:1px solid var(--grid)}}
.ph .sign{{font-size:14px;letter-spacing:.06em}}
.ph .pn{{font-size:11px;color:var(--mute)}}
.pf{{position:absolute;left:128px;right:64px;bottom:36px;font-size:11px;color:var(--mute);border-top:1px solid var(--grid);padding-top:10px}}

/* cover */
.cover .eyebrow{{font-size:11px;color:var(--mute);letter-spacing:.1em}}
.cover .map{{position:absolute;left:96px;top:118px}}
.hero{{position:absolute;left:128px;top:560px;display:flex;align-items:flex-end;gap:22px}}
.big{{font-family:var(--num);font-weight:800;font-size:168px;line-height:.8;letter-spacing:-.04em;color:var(--g)}}
.big span{{font-size:84px;letter-spacing:0;margin-left:4px}}
.big-cap{{font-size:26px;line-height:1.35;padding-bottom:6px}}
.cover h1{{position:absolute;left:128px;top:740px;font-weight:400;font-size:40px;line-height:1.32;letter-spacing:.02em}}
.byline{{position:absolute;left:128px;top:880px;font-size:14px;color:var(--mute);letter-spacing:.04em}}

/* p2 */
.intro h2{{font-weight:400;font-size:40px;letter-spacing:.04em;line-height:1.2}}
.lede{{font-size:14px;line-height:1.75;color:var(--mute);margin-top:12px}}
.stations{{margin-top:56px;display:flex;flex-direction:column;gap:44px}}
.station{{position:relative;display:grid;grid-template-columns:168px 1fr;align-items:baseline;column-gap:20px}}
.st-node{{position:absolute;left:-79px;top:2px}}
.st-num{{font-family:var(--num);font-weight:800;font-size:40px;line-height:1;letter-spacing:-.02em;color:var(--g)}}
.st-txt b{{display:block;font-weight:400;font-size:26px;line-height:1.3}}
.st-txt span{{display:block;font-size:14px;line-height:1.7;color:var(--mute);margin-top:6px}}

/* p3 charts */
.chart-block{{margin-bottom:64px}}
.ch-head{{position:relative;display:flex;gap:14px;align-items:flex-start;margin-bottom:18px}}
.ch-head .node{{position:absolute;left:-75px;top:0}}
.ch-head h3{{font-weight:400;font-size:26px;line-height:1.3}}
.sub{{font-family:var(--mono);font-size:11px;color:var(--mute);margin-top:8px;letter-spacing:.02em}}
.two{{display:grid;grid-template-columns:1fr 1fr;column-gap:2px}}

.ax{{font-family:var(--mono);font-size:11px;fill:var(--mute)}}
.lab{{font-family:var(--zh);font-size:14px;fill:var(--mute)}}
.lab.hl,.val.hl{{fill:var(--ink);font-weight:700}}
.cat{{font-family:var(--zh);font-size:14px;fill:var(--ink)}}
.val{{font-family:var(--num);font-weight:600;font-size:14px;fill:var(--mute)}}

/* p4 */
.recs{{margin-top:40px;display:flex;flex-direction:column;gap:34px}}
.rec{{position:relative}}
.rec h3{{font-weight:400;font-size:26px;line-height:1.3}}
.rec p{{font-size:14px;line-height:1.75;color:var(--mute);margin-top:6px;max-width:520px}}
.end-node{{width:40px;height:40px;font-family:var(--zh);font-weight:400;font-size:17px;padding-top:0}}
.endtxt{{font-size:11px !important;color:var(--g) !important;letter-spacing:.1em !important;padding-top:12px}}
.method{{position:absolute;left:128px;right:64px;top:700px;border-top:2px solid var(--ink);padding-top:16px}}
.method h4{{font-weight:600;font-size:11px;letter-spacing:.1em;margin-bottom:12px}}
dl{{display:grid;grid-template-columns:64px 1fr;row-gap:8px;font-size:14px;line-height:1.6}}
dt{{color:var(--mute)}}
.note{{font-size:11px;color:var(--mute);margin-top:18px;font-family:var(--mono)}}
@media print{{html,body{{background:var(--paper);-webkit-print-color-adjust:exact;print-color-adjust:exact}}body{{padding:0;gap:0;display:block}}.page{{box-shadow:none;width:210mm;height:297mm;break-after:page}}.page:last-child{{break-after:auto}}}}
'''

HTML = f'''<!doctype html>
<html lang="zh-Hant"><head><meta charset="utf-8">
<title>港灣市 2026 單車通勤年度報告（示意）</title>
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Chocolate+Classical+Sans&family=Overpass:wght@400;600;800&family=Overpass+Mono:wght@400;600&display=swap" rel="stylesheet">
<style>{CSS}</style></head>
<body>{p1}{p2}{p3}{p4}</body></html>'''

OUT.write_text(HTML, encoding="utf-8")
print("wrote", OUT)
