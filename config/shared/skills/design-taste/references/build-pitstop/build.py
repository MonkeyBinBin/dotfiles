#!/usr/bin/env python3
"""Build the 6-slide 16:9 deck with static SVG charts."""
import pathlib

BG = "#0D0E11"; PANEL = "#17191E"; LINE = "#2A2D34"; TXT = "#F2F3F5"; T2 = "#A3A8B3"; T3 = "#7D8390"
PURPLE = "#B26BFF"; GREEN = "#35D07F"; YELLOW = "#F2C94C"
OUT = pathlib.Path(__file__).with_name("index.html")
N = 6


def flap(text, cls=""):
    """Render a time string as split-flap tiles; ':' stays a bare glyph."""
    out = []
    for ch in text:
        if ch in ":.":
            out.append(f'<span class="sep">{ch}</span>')
        else:
            out.append(f'<span class="tile">{ch}</span>')
    return f'<span class="flap {cls}">{"".join(out)}</span>'


def corner(n, label):
    return (f'<div class="corner"><span class="mono lap">LAP {n:02d} / {N:02d}</span>'
            f'<span class="mono sect">{label}</span></div>')


def mmss(sec):
    return f"{sec // 60}:{sec % 60:02d}"


SECTORS = [  # name, before (s), after (s), command
    ("安裝相依", 220, 20, "pnpm i --offline"),
    ("型別檢查", 250, 18, "tsc -b --incremental"),
    ("單元測試", 210, 32, "vitest --shard=1/4"),
    ("打包", 172, 18, "turbo build --cache"),
]
PITS = [
    ("01", "相依改用 pnpm<br>＋快取 store", "CI 不再每次重新下載<br>1,900 個套件", 200, "安裝相依"),
    ("02", "型別檢查<br>拆成專案參照", "只重查改到的套件，<br>不再整個 repo 掃一次", 232, "型別檢查"),
    ("03", "測試分成<br>4 片平行跑", "最慢的一片決定總時間，<br>片與片的差距壓到 5 秒內", 178, "單元測試"),
    ("04", "打包接上<br>遠端快取", "沒改到的套件，<br>直接拿上一次的產物", 154, "打包"),
]
WEEKS = [14.2, 14.3, 14.0, 10.9, 10.8, 7.1, 7.0, 7.2, 4.2, 4.1, 1.5, 1.47]
PIT_WEEK = {"01": 3, "02": 5, "03": 8, "04": 10}


# ---------- P2 timing tower ----------
def tower():
    total = sum(s[1] for s in SECTORS)
    worst = max(SECTORS, key=lambda s: s[1])[0]
    rows = []
    for name, before, _, _ in SECTORS:
        w = before / total * 100
        slow = name == worst
        tag = '<span class="tag y">最慢</span>' if slow else ""
        rows.append(f'''<div class="trow{' slow' if slow else ''}">
          <span class="tname">{name}{tag}</span>
          <span class="tbar"><i style="width:{w * 2.6:.1f}%"></i></span>
          <span class="ttime num">{mmss(before)}</span>
          <span class="tpct num">{w:.0f}%</span></div>''')
    rows.append(f'''<div class="trow total"><span class="tname">一圈</span><span class="tbar"></span>
      <span class="ttime num">{mmss(total)}</span><span class="tpct num">100%</span></div>''')
    return "".join(rows)


# ---------- P4 trend chart ----------
def trend():
    W, H = 1500, 520
    L, R, T, B = 80, 40, 30, 56
    pw, ph = W - L - R, H - T - B
    ymax = 16
    X = lambda i: L + pw * i / (len(WEEKS) - 1)
    Y = lambda v: T + ph * (1 - v / ymax)
    s = [f'<svg viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="12 週 CI 建置時間中位數折線圖，四次進站後逐步下降">']
    for v in (0, 4, 8, 12, 16):
        s.append(f'<line x1="{L}" x2="{L+pw}" y1="{Y(v)}" y2="{Y(v)}" stroke="{LINE}" stroke-width="1"/>')
        s.append(f'<text x="{L-18}" y="{Y(v)+9}" text-anchor="end" class="ax">{v}</text>')
    for i in range(len(WEEKS)):
        s.append(f'<text x="{X(i)}" y="{H-14}" text-anchor="middle" class="ax">W{i+1}</text>')
    for pit, wk in PIT_WEEK.items():
        x = (X(wk - 1) + X(wk)) / 2
        s.append(f'<line x1="{x}" x2="{x}" y1="{T}" y2="{T+ph}" stroke="{T3}" stroke-width="1.5" stroke-dasharray="6 4"/>')
        s.append(f'<text x="{x+10}" y="{T+22}" class="pit">PIT {pit}</text>')
    d = "M" + " L".join(f"{X(i):.1f} {Y(v):.1f}" for i, v in enumerate(WEEKS))
    s.append(f'<path d="{d}" fill="none" stroke="{GREEN}" stroke-width="4" stroke-linejoin="round" stroke-linecap="round"/>')
    for i in (0, len(WEEKS) - 1):
        s.append(f'<circle cx="{X(i)}" cy="{Y(WEEKS[i])}" r="8" fill="{GREEN}" stroke="{BG}" stroke-width="3"/>')
    s.append(f'<text x="{X(0)}" y="{Y(WEEKS[0])-22}" class="lab">14:12</text>')
    s.append(f'<text x="{X(11)-6}" y="{Y(WEEKS[-1])-22}" text-anchor="end" class="lab g">1:28</text>')
    s.append("</svg>")
    return "".join(s)


# ---------- P5 sector compare ----------
def compare():
    best = max(SECTORS, key=lambda s: s[1] - s[2])[0]
    rows = ['<div class="crow head mono"><span>SECTOR</span><span>改動前</span><span>改動後</span><span>差</span></div>']
    for name, b, a, _ in SECTORS:
        hl = name == best
        tag = '<span class="tag p">改善最多</span>' if hl else ""
        rows.append(f'''<div class="crow{' best' if hl else ''}"><span class="cname">{name}{tag}</span>
          <span class="num old">{mmss(b)}</span><span class="num new">{mmss(a)}</span>
          <span class="num diff">−{mmss(b - a)}</span></div>''')
    tb = sum(s[1] for s in SECTORS); ta = sum(s[2] for s in SECTORS)
    rows.append(f'''<div class="crow total"><span class="cname">一圈</span><span class="num old">{mmss(tb)}</span>
      <span class="num new">{mmss(ta)}</span><span class="num diff">−{mmss(tb - ta)}</span></div>''')
    return "".join(rows)


pits_html = "".join(f'''<div class="pitcard">
  <div class="pc-top"><span class="mono pc-no">PIT {no}</span><span class="mono pc-sec">{sec}</span></div>
  <h3>{title}</h3><p>{desc}</p>
  <div class="pc-save"><span class="num">−{mmss(save)}</span><span class="tag g">省下</span></div>
  <code class="mono">$ {next(s[3] for s in SECTORS if s[0] == sec)}</code>
</div>''' for no, title, desc, save, sec in PITS)

slides = [
f'''<section class="slide s1">
  {corner(1, "FRONTEND PLATFORM · 2026 Q4")}
  <div class="race">
    <div class="rt"><span class="mono rl">BEFORE</span>{flap("14:12", "dim")}</div>
    <div class="arrow">→</div>
    <div class="rt"><span class="mono rl g">AFTER</span>{flap("01:28", "hero")}</div>
  </div>
  <h1>十四分鐘的建置，<br>怎麼變成九十秒</h1>
  <p class="by">前端平台組 · 每月技術分享 · 2026.12</p>
</section>''',
f'''<section class="slide">
  {corner(2, "SECTOR TIMES · BEFORE")}
  <h2>一圈 14 分 12 秒，<br>時間花在哪</h2>
  <p class="lede">CI 建置的中位數，拆成四段</p>
  <div class="tower">{tower()}</div>
</section>''',
f'''<section class="slide">
  {corner(3, "PIT STOPS")}
  <h2>四次進站，一次只換一個輪胎</h2>
  <p class="lede">每次只改一段，量完才做下一個</p>
  <div class="pits">{pits_html}</div>
</section>''',
f'''<section class="slide">
  {corner(4, "LAP TIME · 12 WEEKS")}
  <h2>每次進站之後，圈速都掉一階</h2>
  <p class="lede mono">CI 建置時間中位數（分鐘），每週</p>
  <div class="trend">{trend()}</div>
</section>''',
f'''<section class="slide">
  {corner(5, "SECTOR TIMES · AFTER")}
  <h2>型別檢查從最慢，<br>變成改善最多的一段</h2>
  <div class="compare">{compare()}</div>
</section>''',
f'''<section class="slide s6">
  {corner(6, "NEXT LAP")}
  <h2>下一圈</h2>
  <ol class="next">
    <li><span class="num">01</span><div><b>把 E2E 測試拉進同一條管線</b><span>目前另外跑 9 分鐘，目標 3 分鐘內</span></div></li>
    <li><span class="num">02</span><div><b>本機也接上遠端快取</b><span>拉下分支後第一次建置不用從零開始</span></div></li>
    <li><span class="num">03</span><div><b>每個 PR 顯示分段計時</b><span>哪一段變慢，在 review 時就看得到</span></div></li>
  </ol>
  <div class="qa">{flap("Q&A", "qaf")}<span class="mono pl">PIT LANE OPEN</span></div>
</section>''',
]

CSS = f'''
:root{{--bg:{BG};--panel:{PANEL};--line:{LINE};--t1:{TXT};--t2:{T2};--t3:{T3};--p:{PURPLE};--g:{GREEN};--y:{YELLOW};
  --zh:"Chiron Hei HK",sans-serif;--num:"Titillium Web",sans-serif;--mono:"JetBrains Mono",ui-monospace,monospace}}
*{{box-sizing:border-box;margin:0;padding:0}}
body{{background:#000;font-family:var(--zh);color:var(--t1)}}
.slide{{position:relative;width:1920px;height:1080px;overflow:hidden;background:var(--bg);padding:176px 128px 128px;margin-bottom:24px}}
.mono{{font-family:var(--mono);letter-spacing:.04em}}
.num{{font-family:var(--num);font-weight:700}}
.corner{{position:absolute;left:128px;right:128px;top:64px;display:flex;justify-content:space-between;font-size:24px;color:var(--t3);border-bottom:1px solid var(--line);padding-bottom:18px}}
.corner .lap{{color:var(--t2)}}
h1{{font-weight:900;font-size:88px;line-height:1.18;letter-spacing:.01em}}
h2{{font-weight:900;font-size:72px;line-height:1.2;letter-spacing:.01em}}
.lede{{font-size:28px;color:var(--t2);margin-top:20px}}
.tag{{display:inline-block;font-family:var(--zh);font-weight:700;font-size:24px;line-height:1;padding:8px 14px 7px;border-radius:999px;margin-left:16px;vertical-align:middle;color:var(--bg)}}
.tag.y{{background:var(--y)}} .tag.g{{background:var(--g)}} .tag.p{{background:var(--p)}}

/* split flap */
.flap{{display:inline-flex;align-items:center;gap:10px;font-family:var(--num);font-weight:700;line-height:1}}
.tile{{position:relative;display:inline-flex;justify-content:center;width:.66em;padding:.08em 0 .04em;border-radius:.06em;
  background:linear-gradient(#22252C 0 50%,#1B1E24 50% 100%)}}
.tile::after{{content:"";position:absolute;left:0;right:0;top:50%;height:3px;margin-top:-1.5px;background:var(--bg)}}
.sep{{padding:0 .02em;margin-top:-.08em}}

/* s1 */
.race{{display:flex;align-items:flex-end;gap:56px;margin-top:8px}}
.rt{{display:flex;flex-direction:column;gap:18px}}
.rl{{font-size:24px;color:var(--t3)}} .rl.g{{color:var(--g)}}
.flap.dim{{font-size:150px;color:var(--t3)}}
.flap.hero{{font-size:250px;color:var(--g)}}
.arrow{{font-family:var(--num);font-size:96px;color:var(--t3);padding-bottom:60px}}
.s1 h1{{margin-top:96px}}
.by{{font-size:28px;color:var(--t2);margin-top:28px}}

/* s2 tower */
.tower{{margin-top:64px;border-top:1px solid var(--line)}}
.trow{{display:grid;grid-template-columns:420px 1fr 200px 120px;align-items:center;height:104px;border-bottom:1px solid var(--line);font-size:36px}}
.tbar{{height:28px;position:relative}}
.tbar i{{position:absolute;left:0;top:0;bottom:0;background:#3A3E47;border-radius:0 6px 6px 0}}
.trow.slow .tbar i{{background:var(--y)}}
.ttime{{text-align:right;font-size:56px}}
.trow.slow .ttime{{color:var(--y)}}
.tpct{{text-align:right;font-size:28px;color:var(--t2);font-weight:600}}
.trow.total{{border-bottom:none;font-weight:900}}
.trow.total .ttime{{font-size:64px}}

/* s3 pits */
.pits{{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:24px;margin-top:64px}}
.pitcard{{background:var(--panel);border-radius:20px;padding:36px 32px 32px;display:flex;flex-direction:column;min-height:600px;border-top:4px solid var(--g)}}
.pc-top{{display:flex;justify-content:space-between;font-size:24px}}
.pc-no{{color:var(--g)}} .pc-sec{{color:var(--t3)}}
.pitcard h3{{font-weight:900;font-size:36px;line-height:1.3;margin-top:36px}}
.pitcard p{{font-size:24px;line-height:1.55;color:var(--t2);margin-top:16px}}
.pc-save{{display:flex;align-items:center;margin-top:auto;padding-top:24px}}
.pc-save .num{{font-size:72px;color:var(--g);line-height:1}}
.pitcard code{{display:block;font-size:24px;color:var(--t3);margin-top:20px;white-space:nowrap}}

/* s4 trend */
.trend{{margin-top:48px}}
.ax{{font-family:var(--mono);font-size:24px;fill:var(--t3)}}
.pit{{font-family:var(--mono);font-size:24px;fill:var(--t2)}}
.lab{{font-family:var(--num);font-weight:700;font-size:40px;fill:var(--t2)}}
.lab.g{{fill:var(--g)}}

/* s5 compare */
.compare{{margin-top:64px}}
.crow{{display:grid;grid-template-columns:1fr 260px 260px 260px;align-items:center;height:108px;border-bottom:1px solid var(--line);font-size:36px}}
.crow.head{{height:60px;font-size:24px;color:var(--t3)}}
.crow.head span:not(:first-child),.crow .num{{text-align:right}}
.crow .num{{font-size:56px}}
.crow .old{{color:var(--t3)}}
.crow .diff{{color:var(--g)}}
.crow.best .new,.crow.best .diff{{color:var(--p)}}
.crow.total{{border-bottom:none;font-weight:900}}
.crow.total .new{{color:var(--g)}}

/* s6 */
.next{{list-style:none;margin-top:64px;display:flex;flex-direction:column;gap:40px;max-width:1100px}}
.next li{{display:flex;gap:40px;align-items:baseline}}
.next .num{{font-size:56px;color:var(--g);width:80px}}
.next b{{display:block;font-weight:900;font-size:44px}}
.next span:not(.num){{display:block;font-size:28px;color:var(--t2);margin-top:10px}}
.qa{{position:absolute;right:128px;bottom:128px;display:flex;flex-direction:column;align-items:flex-end;gap:20px}}
.qa .tile{{width:.78em}}
.flap.qaf{{font-size:160px;color:var(--t1)}}
.pl{{font-size:24px;color:var(--g)}}
'''

HTML = f'''<!doctype html>
<html lang="zh-Hant"><head><meta charset="utf-8">
<title>十四分鐘的建置，怎麼變成九十秒（示意）</title>
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Chiron+Hei+HK:wght@400;500;700;900&family=Titillium+Web:wght@600;700;900&family=JetBrains+Mono:wght@400;700&display=swap" rel="stylesheet">
<style>{CSS}</style></head>
<body>{"".join(slides)}</body></html>'''

OUT.write_text(HTML, encoding="utf-8")
print("wrote", OUT)
