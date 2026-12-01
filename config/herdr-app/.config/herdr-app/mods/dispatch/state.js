// What the whole railway is up to, shared by every role: each agent is a train with a code, a destination (its title)
// and a status word, in the inks of a night dispatch office (amber LED on black, signal lamps).
import { agents, spaces, panes, home, terminals, shared, setShared } from "herdr";
import { byContact } from "./kit/contacts.js";
import { trainCode } from "./kit/trains.js";

export const ICON = "mods/dispatch/icons";

export const INK = {
  night: "#07090b", board: "#0d1013", flap: "#15191d", flapLo: "#1b2025", seam: "#030405",
  // Solari's off-white on matte black flaps; the status column keeps the signal colours
  cream: "#f2ead8", creamDim: "#8a8476", stopFlap: "#3a0d0a", stopFlapLo: "#45110d",
  amber: "#ffb03a", amberDim: "#8a5c1c", amberFaint: "#3a2a12",
  green: "#5cf08a", yellow: "#ffe05a", red: "#ff4a3a", redDeep: "#4a0e0a", steel: "#6a8aa8", steelDim: "#34465a",
  rail: "#5a4a36", plate: "#e8a03a", plateLo: "#d08c2c", plateText: "#1e1406",
};

// Who needs the person first.
export const RANK = { blocked: 0, done: 1, working: 2, idle: 3 };
export const WORD = { working: "RUNNING", done: "ARRIVED", blocked: "SIGNAL STOP", idle: "DEPOT" };
export const STATUS_INK = { working: INK.amber, done: INK.yellow, blocked: INK.red, idle: INK.steel };
// The signal lamp beside each track.
export const LAMP = { working: INK.green, done: INK.yellow, blocked: INK.red, idle: INK.steelDim };

/** A space's line name: Herdr's own name for it. That's the one someone gave it (space.rename), else where its first
 *  terminal is now (its repo, else its folder, "~" at home), so switching tabs or focus never changes it. */
export const lineName = (s) => s?.name ?? "";

/** The folder behind a line's name: its first tab's first pane with one (Herdr names an unnamed space after its first
 *  terminal), else any of its panes with one. */
function lineCwd(s) {
  const all = panes().filter((p) => p.cwd), first = [...s.tabs].sort((x, y) => x.index - y.index)[0]?.id;
  return all.find((p) => p.tab === first)?.cwd || all.find((p) => s.tabs.some((tb) => tb.id === p.tab))?.cwd || null;
}

/** A line's hover text: its name and the folder it's in. */
export function lineTitle(s) {
  const line = lineName(s), cwd = s ? lineCwd(s) : null;
  return cwd ? `${line} · ${shortPath(cwd, s.machine)}` : line;
}

const trim = (path) => path.replace(/\/+$/, "");
/** A whole path, "~" for this machine's home (home() is this machine's, so only a local path can be one). */
export const shortPath = (path, machine = null) => {
  const h = machine == null ? home() : null;
  return h && (path === h || path.startsWith(trim(h) + "/")) ? "~" + path.slice(trim(h).length) : path;
};

export const tabsById = () => new Map(spaces().flatMap((s) => s.tabs.map((tb) => [tb.id, tb])));

/** Every agent as a train, oldest first: { agent, code, dest, line, cwd, remark, status, since }; its line is its
 *  space's (lineName), and `cwd` the folder its own pane is in, else the first in its tab, for the hover text. */
export function trains() {
  const tabs = tabsById(), all = panes(), cwds = new Map(all.map((p) => [p.pane, p.cwd])), terms = new Map(terminals().map((t) => [t.address, t]));
  const byId = new Map(spaces().map((s) => [s.id, s])), lines = new Map();
  const lineOf = (id) => {
    if (!lines.has(id)) lines.set(id, lineName(byId.get(id)) || null);
    return lines.get(id);
  };
  return byContact(agents()).map((a, i) => {
    const tab = tabs.get(a.tab), machine = byId.get(a.space)?.machine ?? null;
    const cwd = cwds.get(a.pane) || all.find((p) => p.tab === a.tab && p.cwd)?.cwd;
    return {
      agent: a,
      code: trainCode(a, i),
      dest: a.title || tab?.name || a.program?.name || a.address,
      line: lineOf(a.space) ?? a.space_name ?? "",
      cwd: cwd ? shortPath(cwd, machine) : null,
      remark: remarkOf(a, terms.get(a.address)),
      schedule: scheduleOf(a, terms.get(a.address)),
      status: a.status,
      since: (a.status === "working" ? tab?.working_since : null) ?? tab?.changed_at ?? null,
    };
  });
}

/** The board's order: whoever needs the person first, then by number. */
export const boardOrder = (list) => [...list].sort((a, b) => RANK[a.status] - RANK[b.status] || (a.code < b.code ? -1 : 1));

/** "NOW", "12M", "3H", "2D". */
export function since(ms, now = Date.now()) {
  if (!ms) return "";
  const m = Math.floor((now - ms) / 60000);
  if (m < 1) return "NOW";
  if (m < 60) return `${m}M`;
  const h = Math.floor(m / 60);
  return h < 48 ? `${h}H` : `${Math.floor(h / 24)}D`;
}

// What Claude Code reports on its terminal (the helm-bridge mod): what it's doing, why it stopped, how its tanks are.
const labelsOf = (a) => terminals().find((t) => t.address === a.address)?.labels ?? {};
// the two labels read off a terminal's labels: the kind of tool it's on this turn, and why it stopped
const opOf = (labels) => labels["cc.op"] || "";
const sosOf = (labels) => labels["cc.sos"] || "";
export const workIcon = (a) => opOf(labelsOf(a));
export const stopReason = (a) => sosOf(labelsOf(a));
// What a working train is doing, from the kind of tool it's on this turn (helm-bridge's cc.op), when it hasn't said
const WORK = { edit: "EDITING FILES", bash: "RUNNING COMMANDS", read: "READING CODE", web: "ON THE WEB", agent: "WITH A HELPER", gear: "USING TOOLS" };

/** The board's remark for a train, given its terminal: why it stopped, else what the agent last reported ("Running
 *  tests", a summary), else what kind of work it's on, on one line. */
const remarkOf = (a, term) => {
  const labels = term?.labels ?? {}, op = opOf(labels);
  const work = a.status === "working" && Object.hasOwn(WORK, op) ? WORK[op] : "";
  const said = (a.status === "blocked" && sosOf(labels)) || term?.report?.msg || work;
  return String(said).replace(/\s+/g, " ").trim();
};

/** The cab's gauges: water = context used, coal = budget used (0..100), wrench = failed calls in a row. */
export function gaugesOf(a) {
  const l = labelsOf(a);
  return { water: Number(l["cc.o2"] || 0), coal: Number(l["cc.fuel"] || 0), faults: Number(l["cc.hull"] || 0) };
}

// A run this long overdue on an agent that isn't working isn't coming (its session is gone, or the job was dropped unseen)
const OVERDUE_MS = 5 * 60000;

/** What's scheduled on a train (/loop, CronCreate), or null: { next (ms), every ("30M", "LOOP" or ""), jobs, fired
 *  (this turn was started by one) }. */
function scheduleOf(a, term, now = Date.now()) {
  const l = term?.labels ?? {}, next = Number(l["cc.next"] || 0);
  const fired = a.status === "working" && l["cc.fired"] === "1";
  if (!next || (a.status !== "working" && a.status !== "blocked" && now - next > OVERDUE_MS)) return null;
  return { next, every: l["cc.every"] || "", jobs: Number(l["cc.jobs"] || 1), fired };
}

/** "14:37", or "11/28" for a day or more from now: five characters. */
export function clockAt(ms, now = Date.now()) {
  const d = new Date(ms), two = (n) => String(n).padStart(2, "0");
  return ms - now < 24 * 3600000 ? `${two(d.getHours())}:${two(d.getMinutes())}` : `${two(d.getMonth() + 1)}/${two(d.getDate())}`;
}

/** The icon for what a stop is about ("Bash: git push", "Question", "linear:save_issue"). */
export function stopIcon(reason) {
  const tool = reason.split(":")[0];
  if (tool === "Question") return "ask";
  if (["Edit", "MultiEdit", "Write", "NotebookEdit"].includes(tool)) return "edit";
  if (tool === "Bash") return "bash";
  if (["Read", "Grep", "Glob"].includes(tool)) return "read";
  if (["WebFetch", "WebSearch"].includes(tool)) return "web";
  if (["Agent", "Task"].includes(tool)) return "agent";
  return "gear";
}

// The train models (scripts/herdr-sub/fx/dispatch/train.js). A running service draws a new one at random each run; the
// one a train stands in is shared, so its pane header shows the same train pulling in.
export const MODELS = ["emu", "bullet", "dmu", "loco", "tram"];
export const randomModel = () => MODELS[Math.floor(Math.random() * MODELS.length)];
const MODEL_KEY = "dispatch.trains";
export const modelOf = (address) => shared(MODEL_KEY)?.[address] ?? MODELS[(Number(address.match(/\d+/)?.[0]) || 0) % MODELS.length];
export function rememberModel(address, model) {
  const all = shared(MODEL_KEY) ?? {};
  if (all[address] !== model) setShared(MODEL_KEY, { ...all, [address]: model });
}
