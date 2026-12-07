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

export class Rebalance {
  constructor() {
    this.done = new Map(); // tab id -> pane set last balanced (or given up on)
    this.waiting = null;   // pane set a timer is waiting on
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
    if (!s || this.done.get(s.id) === s.key || this.waiting === s.key) return;
    this.waiting = s.key;
    cx.timer.after(SETTLE_MS, (cx) => this.fire(cx, s.key));
  }

  fire(cx, key) {
    if (this.waiting === key) this.waiting = null;
    const s = this.shown();
    // moved on, or changed again (a newer timer has it)
    if (!s || s.key !== key || this.done.get(s.id) === key) return;
    if (this.running) {
      this.waiting = key;
      cx.timer.after(SETTLE_MS, (cx) => this.fire(cx, key));
      return;
    }
    this.running = true;
    cx.spawn(async () => {
      try {
        // a login shell, so hc, jq and herdr-app are on PATH
        const r = await exec("/bin/zsh", ["-lc", `exec "$HOME/${SCRIPT}" "$0"`, s.id], { timeout: 20000 });
        // 2: no longer on screen; try again when it shows. Anything else is final for this pane set.
        if (r.code !== 2) this.done.set(s.id, key);
      } catch {
        this.done.set(s.id, key);
      } finally {
        this.running = false;
      }
    });
  }
}
