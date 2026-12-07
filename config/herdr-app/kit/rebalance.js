// Evens out the panes of a delegate tab ("派工 <terminal>", made by the delegate skill's run.sh) once it shows.
// Herdr adopts each labelled child by halving the last pane (three children end up around 75/12/12), and pane.resize
// only reaches a tab on screen, so run.sh can't fix a background tab itself. When the shown tab is a delegate tab
// whose panes have changed and stayed put for SETTLE_MS, this runs the skill's rebalance.sh on it; widths the person
// sets afterwards are left alone until a pane comes or goes.
// Call watch(cx) from a render that runs while the layout shows (render reruns on focus and terminal changes).
import { exec, focused, panes, spaces, checking } from "herdr";

const PREFIX = "派工 ";
const SCRIPT = ".claude/skills/delegate/scripts/rebalance.sh";
const SETTLE_MS = 800;
const BUSY_TRIES = 5;

export class Rebalance {
  constructor() {
    this.done = new Map(); // tab id -> pane set last balanced (or given up on)
    this.waiting = null;   // pane set a timer is waiting on
    this.parked = null;    // pane set the script found off screen: wait until the tab is left and shown again
    this.busy = new Map(); // pane set -> tries that found another run holding the tab
    this.running = false;
  }

  // The shown delegate tab and its pane set, or null
  shown() {
    const f = focused();
    if (!f?.tab) return null;
    // only this computer's spaces: rebalance.sh reads terminals with the local hc
    const tab = spaces().filter((s) => !s.machine).flatMap((s) => s.tabs).find((t) => t.id === f.tab);
    if (!tab || !tab.name.startsWith(PREFIX) || tab.zoomed || tab.panes < 2) return null;
    return { id: tab.id, key: `${tab.id}:${panes().filter((p) => p.tab === tab.id).map((p) => p.pane).join(",")}` };
  }

  watch(cx) {
    if (checking()) return;
    const s = this.shown();
    if (this.parked && this.parked !== s?.key) this.parked = null;
    if (!s || this.done.get(s.id) === s.key || this.waiting === s.key || this.parked === s.key) return;
    this.waiting = s.key;
    cx.timer.after(SETTLE_MS, (cx) => this.fire(cx, s.key));
  }

  fire(cx, key) {
    if (this.waiting === key) this.waiting = null;
    const s = this.shown();
    // moved on, or changed again (a newer timer has it)
    if (!s || s.key !== key || this.done.get(s.id) === key || this.parked === key) return;
    if (this.running) return this.retry(cx, key);
    this.running = true;
    cx.spawn(async (cx) => {
      try {
        // a login shell, so hc, jq and herdr-app are on PATH
        const r = await exec("/bin/zsh", ["-lc", `exec "$HOME/${SCRIPT}" "$0"`, s.id], { timeout: 20000 });
        this.running = false;
        // 2: off screen by the script's reckoning (the person moved on, or Herdr's status disagrees with focus):
        // retrying while this stays shown could spin, so wait for the tab to be left and shown again.
        // 3: another run has the tab and may yet give up: retry a few times. Anything else is final.
        if (r.code === 2) this.parked = key;
        else if (r.code === 3 && (this.busy.get(key) ?? 0) < BUSY_TRIES) {
          this.busy.set(key, (this.busy.get(key) ?? 0) + 1);
          this.retry(cx, key);
        } else {
          this.busy.delete(key);
          this.done.set(s.id, key);
        }
      } catch {
        this.running = false;
        this.done.set(s.id, key);
      }
    });
  }

  retry(cx, key) {
    this.waiting = key;
    cx.timer.after(SETTLE_MS, (cx) => this.fire(cx, key));
  }
}
