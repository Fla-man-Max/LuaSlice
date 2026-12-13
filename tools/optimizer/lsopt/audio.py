"""Re-encodes music at a lower bitrate, and proves that it still lines up with the charts."""

from __future__ import annotations

import math
import os
import sys
from array import array

from . import ffmpeg, media

# libvorbis quality levels and the bitrate each one aims for, on stereo 44.1 kHz.
QUALITY_FOR_KBPS = {128: 4, 160: 5, 192: 6, 224: 7, 256: 8}

MINIMUM_SAVING = 0.15

# How far, in samples each way, the alignment search looks.
SEARCH = 512
WINDOW = 2048


def quality_for(kbps: int) -> int:
    if kbps not in QUALITY_FOR_KBPS:
        raise ValueError(f"choose one of these bitrates: {sorted(QUALITY_FOR_KBPS)}")
    return QUALITY_FOR_KBPS[kbps]


def encode(program: str, source: str, target: str, kbps: int) -> None:
    os.makedirs(os.path.dirname(target), exist_ok=True)
    # Vorbis comments, such as loop points, belong to the stream and are carried over with it.
    ffmpeg.run(
        program,
        ["-y", "-i", source, "-map", "0:a:0", "-map_metadata:s:a", "0:s:a:0", "-c:a", "libvorbis", "-q:a", str(quality_for(kbps)), target],
    )


def decode(program: str, path: str) -> array:
    """The samples the way a player gets them: 16 bit, with the file's own channels and rate."""
    samples = array("h")
    samples.frombytes(ffmpeg.run(program, ["-i", path, "-map", "0:a:0", "-f", "s16le", "-acodec", "pcm_s16le", "-"]))
    if sys.byteorder == "big":
        samples.byteswap()
    return samples


def mono(samples: array, channels: int, start: int, count: int) -> list[int]:
    return [sum(samples[i * channels : (i + 1) * channels]) for i in range(start, start + count)]


def find_offset(original: array, converted: array, channels: int) -> int | None:
    """How many frames later the converted audio is, measured on a loud stretch of the original.

    None when there is nothing loud enough to measure, as in a silent file.
    """
    frames = min(len(original), len(converted)) // channels
    window = min(WINDOW, frames - 2 * SEARCH)
    if window < 64:
        return None

    best_start, best_energy = None, 0
    for step in range(1, 40):
        start = SEARCH + (frames - 2 * SEARCH - window) * step // 40
        chunk = original[start * channels : (start + window) * channels : 7]
        energy = sum(value * value for value in chunk)
        if energy > best_energy:
            best_start, best_energy = start, energy
    if best_start is None:
        return None

    reference = mono(original, channels, best_start, window)
    searched = mono(converted, channels, best_start - SEARCH, window + 2 * SEARCH)

    def distance(offset: int) -> int:
        base = offset + SEARCH
        return sum((a - b) * (a - b) for a, b in zip(reference, searched[base : base + window]))

    # Zero first, so a tie, as in a perfectly repeating tone, counts as aligned.
    return min(sorted(range(-SEARCH, SEARCH + 1), key=abs), key=distance)


def signal_to_noise(original: array, converted: array) -> float | None:
    """A rough measure of how much changed, from stretches spread over the file. It does not say
    whether the difference can be heard: that is what listening is for."""
    length = min(len(original), len(converted))
    signal = noise = 0
    for step in range(48):
        start = max(0, (length - 4096) * step // 48)
        for a, b in zip(original[start : start + 4096], converted[start : start + 4096]):
            signal += a * a
            noise += (a - b) * (a - b)
    if signal == 0:
        return None
    return 99.0 if noise == 0 else round(10 * math.log10(signal / noise), 1)


def verify(program: str, source: str, target: str) -> dict:
    """Checks that a converted file can replace the original without moving a single note."""
    before, after = media.read_ogg(source), media.read_ogg(target)
    original, converted = decode(program, source), decode(program, target)
    offset = find_offset(original, converted, before.channels) if before.channels == after.channels else None

    failures = []
    if after.channels != before.channels:
        failures.append(f"channels changed from {before.channels} to {after.channels}")
    if after.sample_rate != before.sample_rate:
        failures.append(f"sample rate changed from {before.sample_rate} to {after.sample_rate}")
    if len(converted) != len(original):
        failures.append(f"length changed by {(len(converted) - len(original)) // max(1, before.channels)} samples")
    if offset is not None and offset != 0:
        failures.append(f"audio moved by {offset} samples")
    if after.size > before.size * (1 - MINIMUM_SAVING):
        failures.append(f"saves less than {int(MINIMUM_SAVING * 100)}%")

    return {
        "passed": not failures,
        "failures": failures,
        "frames": len(original) // max(1, before.channels),
        "offsetSamples": offset,
        "snrDb": signal_to_noise(original, converted),
        "kbpsBefore": round(before.average_kbps),
        "kbpsAfter": round(after.average_kbps),
    }
