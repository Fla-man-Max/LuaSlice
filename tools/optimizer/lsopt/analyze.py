"""Measures an assets folder or a mod. Only reads."""

from __future__ import annotations

import os
from collections import defaultdict

from . import files, media

CATEGORIES = {
    "audio": {".ogg", ".mp3", ".wav"},
    "video": {".mp4", ".mkv", ".webm"},
    "image": {".png", ".jpg", ".jpeg", ".astc"},
    "data": {".json", ".xml", ".txt", ".csv"},
    "script": {".hxc", ".lua", ".luag", ".luap", ".luapg", ".hx"},
    "font": {".ttf", ".otf", ".fnt"},
}

# Above this on either side, some older phones cannot create the texture at all.
LARGE_TEXTURE = 4096


def category_of(extension: str) -> str:
    for name, extensions in CATEGORIES.items():
        if extension in extensions:
            return name
    return "other"


def audio_candidate(info: media.OggInfo, target_kbps: int) -> bool:
    """Only files well above the target are worth another lossy encode."""
    return info.average_kbps > target_kbps * 1.25


def analyze(root: str, target_kbps: int = 192) -> dict:
    if not os.path.isdir(root):
        raise ValueError(f"not a folder: {root}")

    totals: dict[str, dict] = defaultdict(lambda: {"files": 0, "bytes": 0})
    audio, images, largest, problems = [], [], [], []
    by_size: dict[int, list[tuple[str, str]]] = defaultdict(list)

    for relative, full in files.walk(root):
        size = os.path.getsize(full)
        extension = os.path.splitext(relative)[1].lower()
        category = category_of(extension)
        totals[category]["files"] += 1
        totals[category]["bytes"] += size
        largest.append({"path": relative, "bytes": size})
        if size > 0:
            by_size[size].append((relative, full))

        try:
            if extension == ".ogg":
                info = media.read_ogg(full)
                candidate = audio_candidate(info, target_kbps)
                expected = info.seconds * target_kbps * 1000 / 8
                audio.append(
                    {
                        "path": relative,
                        "bytes": size,
                        "seconds": round(info.seconds, 2),
                        "kbps": round(info.average_kbps),
                        "channels": info.channels,
                        "rate": info.sample_rate,
                        "candidate": candidate,
                        "estimatedSaving": max(0, round(size - expected)) if candidate else 0,
                    }
                )
            elif extension == ".png":
                info = media.read_png(full)
                images.append(
                    {
                        "path": relative,
                        "bytes": size,
                        "width": info.width,
                        "height": info.height,
                        "textureBytes": info.texture_bytes,
                    }
                )
        except (ValueError, OSError) as error:
            problems.append({"path": relative, "problem": str(error)})

    duplicates = []
    for size, group in by_size.items():
        if len(group) < 2:
            continue
        by_hash: dict[str, list[str]] = defaultdict(list)
        for relative, full in group:
            by_hash[files.sha1(full)].append(relative)
        for paths in by_hash.values():
            if len(paths) > 1:
                duplicates.append({"bytes": size, "wasted": size * (len(paths) - 1), "paths": paths})

    largest.sort(key=lambda entry: -entry["bytes"])
    audio.sort(key=lambda entry: -entry["bytes"])
    images.sort(key=lambda entry: -entry["textureBytes"])
    duplicates.sort(key=lambda entry: -entry["wasted"])

    candidates = [entry for entry in audio if entry["candidate"]]
    return {
        "root": os.path.abspath(root),
        "targetKbps": target_kbps,
        "totalBytes": sum(entry["bytes"] for entry in totals.values()),
        "categories": dict(totals),
        "largest": largest[:30],
        "audio": audio,
        "audioSummary": {
            "files": len(audio),
            "candidates": len(candidates),
            "candidateBytes": sum(entry["bytes"] for entry in candidates),
            "estimatedSaving": sum(entry["estimatedSaving"] for entry in candidates),
        },
        "images": images[:60],
        "imageSummary": {
            "files": len(images),
            "textureBytes": sum(entry["textureBytes"] for entry in images),
            "overLimit": sum(1 for e in images if max(e["width"], e["height"]) > LARGE_TEXTURE),
            "largeTexture": LARGE_TEXTURE,
        },
        "duplicates": duplicates[:50],
        "duplicateSummary": {"groups": len(duplicates), "wasted": sum(e["wasted"] for e in duplicates)},
        "problems": problems,
    }
