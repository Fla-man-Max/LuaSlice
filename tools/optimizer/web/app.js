"use strict";

// File names come from mods, which anyone can make, so text is only ever added as text.

const token = document.querySelector('meta[name="optimizer-token"]').content;
let state = null;

function element(tag, attributes = {}, ...children) {
  const result = document.createElement(tag);
  for (const [name, value] of Object.entries(attributes)) {
    if (name.startsWith("on")) result.addEventListener(name.slice(2), value);
    else if (value !== false && value !== undefined) result.setAttribute(name, value === true ? "" : value);
  }
  result.append(...children.filter((child) => child !== null && child !== undefined));
  return result;
}

const megabytes = (bytes) => `${(bytes / 1048576).toLocaleString("en-US", { maximumFractionDigits: 1, minimumFractionDigits: 1 })} MB`;
const clock = (seconds) => `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, "0")}`;

function tile(label, value, detail) {
  return element("div", { class: "tile" }, element("div", { class: "label" }, label), element("div", { class: "value" }, value),
    detail ? element("div", { class: "detail" }, detail) : null);
}

function card(title, note, ...children) {
  return element("div", { class: "card" }, element("h2", {}, title), note ? element("p", { class: "note" }, note) : null, ...children);
}

/** columns: [{title, number, value(row), className}] */
function table(columns, rows) {
  const head = element("tr", {}, ...columns.map((c) => element("th", { class: c.number ? "number" : undefined }, c.title)));
  const body = rows.map((row) => element("tr", {}, ...columns.map((c) =>
    element("td", { class: c.number ? "number" : c.className }, c.value(row)))));
  return element("div", { class: "scroll" }, element("table", {}, element("thead", {}, head), element("tbody", {}, ...body)));
}

function missing(command) {
  return card("Nothing to show yet", null, element("p", {}, "Run ", element("code", {}, `python tools/optimizer/optimize.py ${command}`), " and press Reload."));
}

// Size

function sizeTab() {
  const analysis = state.analysis;
  if (!analysis) return [missing("analyze")];

  const items = Object.values(state.conversions.items);
  const saving = (list) => list.reduce((sum, item) => sum + item.originalBytes - item.newBytes, 0);
  const passed = items.filter((item) => item.status !== "failed");
  const approved = items.filter((item) => item.status === "approved");

  const categories = Object.entries(analysis.categories).map(([label, entry]) => ({ label, value: entry.bytes, files: entry.files }))
    .sort((a, b) => b.value - a.value);
  const chart = element("div");
  Charts.bars(chart, categories, megabytes);

  return [
    element("div", { class: "tiles" },
      tile("Assets measured", megabytes(analysis.totalBytes), analysis.root),
      tile("Estimated audio saving", megabytes(analysis.audioSummary.estimatedSaving),
        `${analysis.audioSummary.candidates} files well above ${analysis.targetKbps} kbps`),
      tile("Converted and passed checks", megabytes(saving(passed)), `${passed.length} files, waiting for you or approved`),
      tile("Approved", megabytes(saving(approved)), `${approved.length} files`)),
    card("Size by kind of file", null, chart,
      table([
        { title: "Kind", value: (r) => r.label },
        { title: "Files", number: true, value: (r) => String(r.files) },
        { title: "Size", number: true, value: (r) => megabytes(r.value) },
      ], categories)),
    card("Largest files", null, table([
      { title: "File", className: "path", value: (r) => r.path },
      { title: "Size", number: true, value: (r) => megabytes(r.bytes) },
    ], analysis.largest.slice(0, 15))),
    card("Repeated files", `${analysis.duplicateSummary.groups} groups of identical files repeat ${megabytes(analysis.duplicateSummary.wasted)}. ` +
      "They are listed only: removing one means changing whatever refers to it.", table([
      { title: "Copies", className: "path", value: (r) => r.paths.join("  =  ") },
      { title: "Repeated", number: true, value: (r) => megabytes(r.wasted) },
    ], analysis.duplicates.slice(0, 10))),
  ];
}

// Review

const player = {
  audio: { original: new Audio(), converted: new Audio() },
  path: null,
  version: "original",
};

function audioUrl(path, version) {
  return `/api/audio?path=${encodeURIComponent(path)}&version=${version}`;
}

function choose(path) {
  const playing = !current().paused;
  stop();
  player.path = path;
  for (const version of ["original", "converted"]) {
    player.audio[version].src = audioUrl(path, version);
    player.audio[version].preload = "auto";
  }
  player.version = "original";
  render();
  if (playing) current().play();
}

const current = () => player.audio[player.version];

function stop() {
  for (const audio of Object.values(player.audio)) audio.pause();
}

/** Swaps between the two copies at the same moment of the song. */
function swap(version) {
  if (version === player.version || !player.path) return;
  const from = current();
  const playing = !from.paused;
  const time = from.currentTime;
  from.pause();
  player.version = version;
  current().currentTime = time;
  if (playing) current().play();
  updatePlayer();
}

function updatePlayer() {
  const which = document.getElementById("which");
  if (!which) return;
  which.textContent = `Hearing: ${player.version}`;
  document.getElementById("play").textContent = current().paused ? "Play" : "Pause";
  const seek = document.getElementById("seek");
  seek.max = current().duration || 0;
  if (document.activeElement !== seek) seek.value = current().currentTime;
  document.getElementById("time").textContent = `${clock(current().currentTime)} / ${clock(current().duration || 0)}`;
}

for (const audio of Object.values(player.audio)) {
  for (const event of ["timeupdate", "play", "pause", "loadedmetadata"]) audio.addEventListener(event, updatePlayer);
}

async function decide(paths, status) {
  const response = await fetch("/api/decision", {
    method: "POST",
    headers: { "Content-Type": "application/json", "X-Optimizer-Token": token },
    body: JSON.stringify({ paths, status }),
  });
  if (!response.ok) {
    say(`Could not save the decision (${response.status}). Reload the page.`);
    return;
  }
  for (const path of paths) {
    const item = state.conversions.items[path];
    if (item && item.status !== "failed") item.status = status;
  }
  render();
}

const STATUS = {
  pending: ["waiting", "waiting for you"],
  approved: ["good", "approved"],
  rejected: ["critical", "rejected by you"],
  failed: ["warning", "failed a check"],
};

function badge(item) {
  const [kind, text] = STATUS[item.status];
  const detail = item.status === "failed" ? `: ${item.checks.failures.join("; ")}` : "";
  return element("span", { class: `state ${kind}` }, text + detail);
}

function decisionButtons(item) {
  if (item.status === "failed") return "";
  return element("span", { class: "decision" },
    element("button", { disabled: item.status === "approved", onclick: () => decide([item.path], "approved") }, "Approve"), " ",
    element("button", { disabled: item.status === "rejected", onclick: () => decide([item.path], "rejected") }, "Reject"));
}

function reviewTab() {
  const items = Object.values(state.conversions.items);
  if (!items.length) return [missing("audio --limit 3")];
  const audio = items.filter((item) => item.kind === "audio").sort((a, b) => a.path.localeCompare(b.path));
  const images = items.filter((item) => item.kind === "image").sort((a, b) => (b.originalBytes - b.newBytes) - (a.originalBytes - a.newBytes));
  const percent = (item) => item.newBytes === null ? "" : `${Math.round((1 - item.newBytes / item.originalBytes) * 100)}%`;
  const sections = [];

  if (audio.length) {
    const listen = element("div", { class: "card player" },
      element("h2", {}, player.path ? player.path : "Compare by ear"),
      element("p", { class: "note" }, "Choose a file below. Switching keeps your place in the song. Keys: Space plays, 1 hears the original, 2 the converted copy."),
      player.path ? element("div", { class: "controls" },
        element("button", { id: "play", onclick: () => (current().paused ? current().play() : current().pause()) }, "Play"),
        element("button", { onclick: () => swap("original") }, "Original (1)"),
        element("button", { onclick: () => swap("converted") }, "Converted (2)"),
        element("span", { id: "which", class: "which" }),
        element("input", { id: "seek", type: "range", min: 0, step: 0.1, "aria-label": "Position in the song", oninput: (event) => { current().currentTime = Number(event.target.value); } }),
        element("span", { id: "time" })) : null);

    const rows = table([
      { title: "File", className: "path", value: (i) => i.status === "failed" ? i.path : element("button", { onclick: () => choose(i.path) }, i.path) },
      { title: "Before", number: true, value: (i) => `${megabytes(i.originalBytes)} (${i.checks.kbpsBefore ?? "?"} kbps)` },
      { title: "After", number: true, value: (i) => i.newBytes === null ? "" : `${megabytes(i.newBytes)} (${i.checks.kbpsAfter} kbps)` },
      { title: "Saved", number: true, value: percent },
      { title: "Moved", number: true, value: (i) => i.checks.offsetSamples === undefined || i.checks.offsetSamples === null ? "not measured" : `${i.checks.offsetSamples} samples` },
      { title: "Signal to noise", number: true, value: (i) => i.checks.snrDb ? `${i.checks.snrDb} dB` : "" },
      { title: "Status", value: badge },
      { title: "Decision", value: decisionButtons },
    ], audio);
    rows.querySelectorAll("tbody tr").forEach((row, index) => row.classList.toggle("chosen", audio[index].path === player.path));

    sections.push(listen, card("Music and sounds",
      "Every file listed as waiting has the same number of samples as its original and has not moved. " +
      "That keeps it in time with the chart. It cannot tell whether it sounds as good: only listening can.", rows));
  }

  if (images.length) {
    const waiting = images.filter((item) => item.status === "pending").map((item) => item.path);
    sections.push(card("Images, same pixels", `${images.length} PNG files compressed again. Their image data is byte for byte the same.`,
      element("div", { class: "toolbar" },
        element("button", { disabled: !waiting.length, onclick: () => decide(waiting, "approved") }, `Approve all ${waiting.length} waiting`)),
      table([
        { title: "File", className: "path", value: (i) => i.path },
        { title: "Before", number: true, value: (i) => megabytes(i.originalBytes) },
        { title: "After", number: true, value: (i) => megabytes(i.newBytes ?? i.originalBytes) },
        { title: "Saved", number: true, value: percent },
        { title: "Status", value: badge },
        { title: "Decision", value: decisionButtons },
      ], images.slice(0, 100))));
  }

  sections.push(card("Putting them in the game", "Approved copies only reach a game folder when you ask, and the originals are kept.",
    element("p", {}, element("code", {}, "python tools/optimizer/optimize.py apply"), " and, to undo it, ",
      element("code", {}, "python tools/optimizer/optimize.py restore"))));
  return sections;
}

// Performance and memory

function findingsList(findings) {
  return element("ul", { class: "findings" }, ...findings.map((f) =>
    element("li", {}, element("strong", { class: `state ${f.level}` }, f.title), f.detail || "")));
}

/** The seconds spent in a song, without the first ones after it appeared. */
function playedSeconds(series) {
  let since = null;
  let scene = null;
  return series.filter((second) => {
    if (second.scene !== scene) {
      scene = second.scene;
      since = second.t;
    }
    return scene.startsWith("PlayState: ") && second.t - since >= 3;
  });
}

/** The slowest files of a frame by name, and how many others there were. */
function describeLoads(loads) {
  if (!loads.length) return "nothing seen";
  const shown = [...loads].sort((a, b) => (b.ms || 0) - (a.ms || 0)).slice(0, 3)
    .map((l) => (l.ms === undefined ? l.path : `${l.path} (${l.ms} ms)`)).join(", ");
  return loads.length > 3 ? `${shown}, and ${loads.length - 3} more` : shown;
}

function performanceTab() {
  const data = state.performance;
  if (!data) return [missing("record")];
  const songs = data.scenes.filter((s) => s.name.startsWith("PlayState: ") && s.seconds > 0);
  const frames = songs.reduce((sum, s) => sum + s.averageFps * s.seconds, 0);
  const seconds = songs.reduce((sum, s) => sum + s.seconds, 0);
  const songStutters = data.stutters.filter((s) => s.duringSong).length;
  const peakMemory = Math.max(0, ...data.scenes.map((s) => s.peakMemoryMB));

  const frameChart = element("div");
  const memoryChart = element("div");
  const points = (series, key) => series.map((s) => ({ x: s.t, y: s[key] || 0, label: s.scene }));
  // A loading screen has frames of seconds, which would flatten everything else.
  const playing = playedSeconds(data.series);
  if (playing.length > 1) {
    Charts.line(frameChart, points(playing, "maxMs"), {
      format: (v) => `${v} ms`, formatX: clock,
      limit: { value: data.start.spikeMs || 41.7, label: "slower than this is a stutter" },
    });
  } else frameChart.append("This recording has no song to draw.");
  if (data.series.length > 1) {
    Charts.line(memoryChart, points(data.series, "taskMB"), { format: (v) => `${Math.round(v)} MB`, formatX: clock });
  }

  return [
    element("div", { class: "tiles" },
      tile("Frame rate in songs", seconds ? `${(frames / seconds).toFixed(1)} FPS` : "no song", `target ${data.start.targetFps} FPS`),
      tile("Stutters during songs", String(songStutters), "after the first seconds of each screen"),
      tile("Files loaded during songs", String(data.songLoads.length), `${Math.round(data.songLoads.reduce((s, l) => s + l.totalMs, 0))} ms of waiting`),
      tile("Peak memory", `${Math.round(peakMemory)} MB`, data.start.renderer)),
    card("What the numbers suggest", `${data.log} (${clock(data.durationSeconds)})`, findingsList(data.findings)),
    card("Longest frame of each second during songs, in milliseconds",
      "Loading screens and the first seconds of each song are left out; the tables below include them. The line marks where a frame counts as a stutter.", frameChart),
    card("Memory used by the game, in MB", null, memoryChart),
    card("Screens", "The first seconds after changing screen are left out of these numbers.", table([
      { title: "Screen", className: "path", value: (s) => s.name },
      { title: "Seconds", number: true, value: (s) => String(s.seconds) },
      { title: "Average FPS", number: true, value: (s) => String(s.averageFps ?? "") },
      { title: "95% of frames under", number: true, value: (s) => s.typicalP95Ms === null ? "" : `${s.typicalP95Ms} ms` },
      { title: "Longest frame", number: true, value: (s) => `${Math.round(s.worstMs)} ms` },
      { title: "Stutters", number: true, value: (s) => String(s.stutters) },
      { title: "Memory", number: true, value: (s) => `${Math.round(s.peakMemoryMB)} MB` },
    ], data.scenes)),
    card("Slowest stutters", null, table([
      { title: "When", number: true, value: (s) => clock(s.t) },
      { title: "Screen", value: (s) => s.scene },
      { title: "Frame", number: true, value: (s) => `${Math.round(s.ms)} ms` },
      { title: "During the song", value: (s) => (s.duringSong ? "yes" : "no") },
      { title: "Loaded in that frame", className: "path", value: (s) => describeLoads(s.loads) },
    ], data.stutters.slice(0, 25))),
  ];
}

function memoryTab() {
  const data = state.performance;
  const analysis = state.analysis;
  const sections = [];

  if (data) {
    sections.push(card("Files the game loaded while a song was playing",
      "Each one made the game wait. Loading it before the song starts removes that wait.", data.songLoads.length ? table([
        { title: "File", className: "path", value: (l) => l.path },
        { title: "Kind", value: (l) => l.kind },
        { title: "Times", number: true, value: (l) => String(l.count) },
        { title: "Total wait", number: true, value: (l) => `${l.totalMs} ms` },
        { title: "Longest", number: true, value: (l) => `${l.worstMs} ms` },
        { title: "Song", value: (l) => l.scenes.join(", ") },
      ], data.songLoads.slice(0, 50)) : element("p", { class: "state info" }, "No timed load in this recording. Loads that go around the game's asset loader are not timed.")));
    if ((data.songTextures || []).length) {
      sections.push(card("Images that entered memory while a song was playing", "Seen whichever way they were loaded.", table([
        { title: "Image", className: "path", value: (t) => t.path },
        { title: "Song", value: (t) => t.scenes.join(", ") },
      ], data.songTextures.slice(0, 50))));
    }

    const scenes = data.scenes.filter((s) => s.peakTextureMB > 0).map((s) => ({ label: s.name.replace("PlayState: ", ""), value: s.peakTextureMB }))
      .sort((a, b) => b.value - a.value);
    if (scenes.length) {
      const chart = element("div");
      Charts.bars(chart, scenes, (v) => `${Math.round(v)} MB`);
      sections.push(card("Most texture memory held on each screen", "Decoded size of every texture in the game's cache at that moment.", chart));
    }
    sections.push(card("Largest textures seen in memory", null, table([
      { title: "Texture", className: "path", value: (t) => t.key },
      { title: "Pixels", number: true, value: (t) => `${t.width} x ${t.height}` },
      { title: "Video memory", number: true, value: (t) => `${t.mb} MB` },
    ], data.textures)));
  } else sections.push(missing("record"));

  if (analysis) {
    sections.push(card("Largest images in the files",
      `${analysis.imageSummary.overLimit} images are larger than ${analysis.imageSummary.largeTexture} pixels on one side. ` +
      "The game does not load all images at once: the recording shows which ones it really uses.", table([
        { title: "Image", className: "path", value: (i) => i.path },
        { title: "Pixels", number: true, value: (i) => `${i.width} x ${i.height}` },
        { title: "On disk", number: true, value: (i) => megabytes(i.bytes) },
        { title: "Video memory", number: true, value: (i) => megabytes(i.textureBytes) },
      ], analysis.images.slice(0, 25))));
  }
  return sections;
}

// Page

const TABS = { size: sizeTab, review: reviewTab, performance: performanceTab, memory: memoryTab };
let openTab = "size";

function say(text) {
  document.getElementById("message").textContent = text;
}

function render() {
  if (!state) return;
  const scroll = window.scrollY;
  for (const name of Object.keys(TABS)) {
    const section = document.getElementById(name);
    section.hidden = name !== openTab;
    section.replaceChildren(...(name === openTab ? TABS[name]() : []));
  }
  updatePlayer();
  window.scrollTo(0, scroll);
}

async function load() {
  say("");
  try {
    const response = await fetch("/api/state");
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    state = await response.json();
    render();
  } catch (error) {
    say(`Could not read the reports: ${error.message}. Is the optimizer still running?`);
  }
}

document.getElementById("tabs").addEventListener("click", (event) => {
  const tab = event.target.dataset.tab;
  if (!tab) return;
  openTab = tab;
  if (tab !== "review") stop();
  document.querySelectorAll("#tabs button").forEach((button) => button.classList.toggle("active", button.dataset.tab === tab));
  render();
});
document.getElementById("reload").addEventListener("click", load);
document.addEventListener("keydown", (event) => {
  if (openTab !== "review" || !player.path || event.target.tagName === "INPUT") return;
  if (event.key === "1") swap("original");
  else if (event.key === "2") swap("converted");
  else if (event.key === " ") {
    event.preventDefault();
    current().paused ? current().play() : current().pause();
  }
});

// A link such as /#performance opens that tab.
if (TABS[location.hash.slice(1)]) {
  openTab = location.hash.slice(1);
  document.querySelectorAll("#tabs button").forEach((button) => button.classList.toggle("active", button.dataset.tab === openTab));
}
load();
