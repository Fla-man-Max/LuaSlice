"""Turns a log written by the game's performance recorder into a summary.

Start the game with `--perf-log` to record one. Every line is a JSON object with a `type`:
`start`, `state`, `second`, `spike`, `load`, `textures` and `end`.
"""

from __future__ import annotations

import json
from collections import defaultdict

# A new screen is loading for this long. Slow frames then are expected and counted apart.
SETTLE_SECONDS = 3.0

SERIES_LIMIT = 2000


def read_log(path: str) -> list[dict]:
    events = []
    with open(path, "r", encoding="utf-8", errors="replace") as handle:
        for line in handle:
            try:
                event = json.loads(line)
            except json.JSONDecodeError:
                # A game that crashed can leave its last line unfinished.
                continue
            if isinstance(event, dict) and "type" in event:
                events.append(event)
    return events


def scene_of(event: dict) -> str:
    return f"{event.get('state', '?')}: {event['song']}" if event.get("song") else str(event.get("state", "?"))


def merge_loads(loads: list[dict]) -> list[dict]:
    """One entry per file. A timed image load also adds a texture, which would list it twice."""
    by_path: dict[str, dict] = {}
    for load in loads:
        known = by_path.get(load.get("path"))
        if known is None or ("ms" in load and "ms" not in known):
            by_path[load.get("path")] = load
    return list(by_path.values())


def during_song(event: dict) -> bool:
    """Whether a song was under way, which is when a pause is felt the most."""
    return event.get("playing") is True


def summarize(events: list[dict]) -> dict:
    start = next((e for e in events if e["type"] == "start"), {})
    changes = [e["t"] for e in events if e["type"] == "state"]

    def settling(time: float) -> bool:
        return any(0 <= time - change < SETTLE_SECONDS for change in changes)

    scenes: dict[str, dict] = {}

    def scene(event: dict) -> dict:
        return scenes.setdefault(
            scene_of(event),
            {
                "name": scene_of(event),
                "seconds": 0,
                "frames": 0,
                "time": 0.0,
                "p95": [],
                "worstMs": 0.0,
                "stutters": 0,
                "peakMemoryMB": 0.0,
                "peakTextureMB": 0.0,
            },
        )

    series, stutters, loads_by_path = [], [], defaultdict(lambda: {"count": 0, "ms": 0.0, "worstMs": 0.0, "scenes": set()})
    textures: dict[str, dict] = {}
    # Images that entered memory during a song. Some come with no timed load.
    song_textures: dict[str, set] = defaultdict(set)
    loading_spikes = 0

    for event in events:
        kind = event["type"]
        if kind == "second":
            entry = scene(event)
            entry["peakMemoryMB"] = max(entry["peakMemoryMB"], event.get("taskMB", 0))
            series.append(
                {k: event.get(k) for k in ("t", "fps", "p95Ms", "maxMs", "taskMB", "gcMB")} | {"scene": scene_of(event)}
            )
            if settling(event["t"]):
                continue
            entry["seconds"] += 1
            entry["frames"] += event.get("frames", 0)
            entry["time"] += event.get("frames", 0) * event.get("avgMs", 0) / 1000
            entry["p95"].append(event.get("p95Ms", 0))
            entry["worstMs"] = max(entry["worstMs"], event.get("maxMs", 0))
        elif kind == "spike":
            if settling(event["t"]):
                loading_spikes += 1
                continue
            scene(event)["stutters"] += 1
            stutters.append(
                {
                    "t": event["t"],
                    "ms": event.get("ms", 0),
                    "scene": scene_of(event),
                    "songMs": event.get("songMs"),
                    "duringSong": during_song(event),
                    "loads": merge_loads(event.get("loads", [])),
                }
            )
        elif kind == "load" and during_song(event):
            entry = loads_by_path[(event.get("kind", "?"), event.get("path", "?"))]
            entry["count"] += 1
            entry["ms"] += event.get("ms", 0)
            entry["worstMs"] = max(entry["worstMs"], event.get("ms", 0))
            entry["scenes"].add(scene_of(event))
        elif kind == "texture" and during_song(event):
            song_textures[event.get("path", "?")].add(scene_of(event))
        elif kind == "textures":
            entry = scene(event)
            entry["peakTextureMB"] = max(entry["peakTextureMB"], event.get("totalMB", 0))
            for texture in event.get("largest", []):
                textures[texture["key"]] = texture

    finished = []
    for entry in scenes.values():
        p95 = sorted(entry.pop("p95"))
        time = entry.pop("time")
        entry["averageFps"] = round(entry["frames"] / time, 1) if time else None
        entry["typicalP95Ms"] = p95[len(p95) // 2] if p95 else None
        finished.append(entry)
    finished.sort(key=lambda e: -e["seconds"])

    song_loads = sorted(
        (
            {"kind": k, "path": p, "count": v["count"], "totalMs": round(v["ms"], 1), "worstMs": round(v["worstMs"], 1),
             "scenes": sorted(v["scenes"])}
            for (k, p), v in loads_by_path.items()
        ),
        key=lambda e: -e["totalMs"],
    )
    stutters.sort(key=lambda e: -e["ms"])
    largest = sorted(textures.values(), key=lambda e: -e.get("mb", 0))[:30]

    # A long log is thinned for the charts; the numbers above use every line.
    stride = max(1, len(series) // SERIES_LIMIT + (1 if len(series) % SERIES_LIMIT else 0))

    summary = {
        "start": start,
        "durationSeconds": round(events[-1].get("t", 0), 1) if events else 0,
        "endedCleanly": any(e["type"] == "end" for e in events),
        "scenes": finished,
        "stutters": stutters[:100],
        "stutterCount": len(stutters),
        "loadingSpikes": loading_spikes,
        "songLoads": song_loads,
        "songTextures": [{"path": path, "scenes": sorted(names)} for path, names in sorted(song_textures.items())],
        "textures": largest,
        "series": series[::stride],
    }
    summary["findings"] = findings(summary)
    return summary


def findings(summary: dict) -> list[dict]:
    """What the numbers suggest, the most useful first. Each one says what it is based on."""
    result = []

    song_stutters = [s for s in summary["stutters"] if s["duringSong"]]
    explained = [s for s in song_stutters if s["loads"]]
    if song_stutters:
        result.append(
            {
                "level": "warning",
                "title": f"{len(song_stutters)} stutters during songs",
                "detail": f"The longest frame took {max(s['ms'] for s in song_stutters):.0f} ms. "
                f"{len(explained)} of them happened in a frame that also loaded a file.",
            }
        )

    if summary["songLoads"]:
        total = sum(load["totalMs"] for load in summary["songLoads"])
        result.append(
            {
                "level": "warning" if total > 50 else "info",
                "title": f"{len(summary['songLoads'])} files were loaded while a song was playing",
                "detail": f"The game waited {total:.0f} ms for them in total. Loading them before the song starts would "
                "remove that wait. The slowest: " + ", ".join(load["path"] for load in summary["songLoads"][:3]) + ".",
            }
        )

    timed = {load["path"] for load in summary["songLoads"]}
    untimed = [t for t in summary["songTextures"] if t["path"] not in timed]
    if untimed:
        result.append(
            {
                "level": "info",
                "title": f"{len(untimed)} images entered memory during a song without a timed load",
                "detail": "They were loaded some other way, or built from data already in memory. See the stutter list for "
                "whether a slow frame came with them: " + ", ".join(t["path"] for t in untimed[:3]) + ".",
            }
        )

    huge = [t for t in summary["textures"] if max(t.get("width", 0), t.get("height", 0)) > 4096]
    if huge:
        result.append(
            {
                "level": "info",
                "title": f"{len(huge)} loaded textures are larger than 4096 pixels",
                "detail": "Some older phones cannot create textures this large. The largest is "
                f"{huge[0]['key']} ({huge[0]['width']}x{huge[0]['height']}, {huge[0]['mb']:.0f} MB of video memory).",
            }
        )

    target = summary["start"].get("targetFps") or 60
    for scene in summary["scenes"]:
        if scene["seconds"] >= 5 and scene["averageFps"] and scene["averageFps"] < target * 0.9:
            result.append(
                {
                    "level": "warning",
                    "title": f"{scene['name']} runs below the frame rate target",
                    "detail": f"{scene['averageFps']} FPS on average, with a target of {target}.",
                }
            )

    if not result:
        result.append({"level": "good", "title": "No problem found", "detail": "No stutters, late loads or slow scenes."})
    return result
