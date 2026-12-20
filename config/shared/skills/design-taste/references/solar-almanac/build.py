"""Simulate a household solar + battery day and inject the data into index.html.

Sample data for a design validation: a 5.2 kWp rooftop and a 10 kWh battery in Tainan,
three December days (cloudy, partly cloudy, clear). The page labels it as sample data.
"""
import json
import math
from pathlib import Path

HERE = Path(__file__).parent
CAP = 10.0          # battery kWh
RESERVE = 0.10      # never discharge below 10 %
MAX_RATE = 5.0      # kW charge / discharge
PEAK = 3.7          # clear-sky winter peak, kW
SUNRISE, SUNSET = 6.55, 17.28   # 06:33, 17:17
TARIFF = 3.4        # NT$ per kWh avoided

# Hourly household load (kW), with a midday laundry block placed in the sunny window.
BASE = [0.38, 0.34, 0.32, 0.31, 0.31, 0.36, 0.62, 0.95, 0.78, 0.55, 0.52, 1.55,
        1.70, 1.20, 0.58, 0.55, 0.70, 1.10, 1.62, 1.85, 1.58, 1.20, 0.82, 0.52]

DAYS = [
    ("12/18", "週五", 0.38, 0.42, "陰"),
    ("12/19", "週六", 0.66, 0.36, "多雲"),
    ("12/20", "週日", 0.97, 0.30, "晴"),
]


def production(h, cloud):
    mid = h + 0.5
    if mid <= SUNRISE or mid >= SUNSET:
        return 0.0
    x = (mid - SUNRISE) / (SUNSET - SUNRISE)
    wobble = cloud * (0.88 + 0.12 * math.sin(h * 2.3))  # uneven clouds
    return round(PEAK * math.sin(math.pi * x) ** 1.25 * wobble, 2)


def simulate(cloud, soc0, load_scale):
    soc = soc0 * CAP
    rows = []
    for h in range(24):
        p = production(h, cloud)
        c = round(BASE[h] * load_scale, 2)
        direct = min(p, c)
        surplus = p - c
        charge = discharge = export = imp = 0.0
        if surplus > 0:
            charge = min(surplus, CAP - soc, MAX_RATE)
            export = surplus - charge
            soc += charge
        else:
            need = -surplus
            discharge = min(need, soc - RESERVE * CAP, MAX_RATE)
            discharge = max(discharge, 0)
            imp = need - discharge
            soc -= discharge
        rows.append({
            "h": h, "solar": p, "load": c, "direct": round(direct, 2),
            "charge": round(charge, 2), "discharge": round(discharge, 2),
            "export": round(export, 2), "grid": round(imp, 2),
            "soc": round(100 * soc / CAP, 1),
        })
    return rows, soc / CAP


def summarize(rows):
    tot = lambda k: round(sum(r[k] for r in rows), 1)
    load = tot("load")
    grid = tot("grid")
    return {
        "solar": tot("solar"), "load": load, "direct": tot("direct"),
        "battery": tot("discharge"), "grid": grid, "charge": tot("charge"),
        "export": tot("export"),
        "selfSufficiency": round(100 * (1 - grid / load)),
        "saved": round((load - grid) * TARIFF),
    }


def advice(rows):
    """宜: the longest run of hours whose solar surplus beats 1 kW; 忌: evening grid peak."""
    best, run = [], []
    for r in rows:
        if r["solar"] - r["load"] > 0.6 or (r["solar"] > 2.4):
            run.append(r["h"])
        else:
            best, run = (run if len(run) > len(best) else best), []
    best = run if len(run) > len(best) else best
    evening = [r["h"] for r in rows if r["h"] >= 17 and r["grid"] > 0.05]
    return {"goodFrom": best[0] if best else None, "goodTo": (best[-1] + 1) if best else None,
            "badFrom": evening[0] if evening else None}


days = []
soc = 0.38
for i, (date, dow, cloud, _, weather) in enumerate(DAYS):
    rows, soc = simulate(cloud, soc, 1.0 + 0.04 * (i - 1))
    days.append({"date": date, "dow": dow, "weather": weather, "hours": rows,
                 "sum": summarize(rows), "advice": advice(rows)})

# Fourteen days of self-sufficiency for the history strip; the last three are the days above.
history = [61, 74, 70, 48, 55, 79, 83, 66, 58, 72, 77] + [d["sum"]["selfSufficiency"] for d in days]
month_saved = 1180 + sum(d["sum"]["saved"] for d in days)

data = {"days": days, "history": history, "historyStart": "12/07", "monthSaved": month_saved,
        "sunrise": "06:33", "sunset": "17:17", "sunriseH": SUNRISE, "sunsetH": SUNSET, "cap": CAP}

src = (HERE / "template.html").read_text()
(HERE / "index.html").write_text(src.replace("/*DATA*/null", json.dumps(data, ensure_ascii=False)))
for d in days:
    print(d["date"], d["sum"], d["advice"], "end soc", d["hours"][-1]["soc"])
print("history", history, "month", month_saved)
