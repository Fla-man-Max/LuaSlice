"""Reads what the optimizer needs from media headers, without external libraries."""

from __future__ import annotations

import os
import struct
from dataclasses import dataclass

PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


@dataclass
class OggInfo:
    channels: int
    sample_rate: int
    nominal_kbps: int
    samples: int
    size: int

    @property
    def seconds(self) -> float:
        return self.samples / self.sample_rate if self.sample_rate else 0.0

    @property
    def average_kbps(self) -> float:
        """The bitrate the file really has, which can differ a lot from the nominal one."""
        return self.size * 8 / self.seconds / 1000 if self.seconds else 0.0


def read_ogg(path: str) -> OggInfo:
    """Reads an Ogg Vorbis file. Raises ValueError for anything else, such as Ogg Opus."""
    size = os.path.getsize(path)
    with open(path, "rb") as handle:
        head = handle.read(4096)
        if len(head) < 58 or head[:4] != b"OggS":
            raise ValueError("not an Ogg file")

        # The first page holds the identification header, right after its segment table.
        start = 27 + head[26]
        packet = head[start : start + 30]
        if packet[:8] == b"OpusHead":
            raise ValueError("Ogg Opus, already compact and left as it is")
        if packet[:7] != b"\x01vorbis":
            raise ValueError("not a Vorbis stream")
        channels = packet[11]
        sample_rate, _maximum, nominal = struct.unpack_from("<Iii", packet, 12)
        serial = head[14:18]

        # The length is the position stored in the last page of the same stream.
        # A page is at most about 64 KB, so the last one starts within this much of the end.
        handle.seek(max(0, size - 131072))
        tail = handle.read()

    position = len(tail)
    while True:
        position = tail.rfind(b"OggS", 0, position)
        if position < 0:
            raise ValueError("no final page")
        if position + 18 <= len(tail) and tail[position + 14 : position + 18] == serial:
            samples = struct.unpack_from("<q", tail, position + 6)[0]
            if samples >= 0:
                break

    return OggInfo(channels, sample_rate, max(0, nominal) // 1000, samples, size)


@dataclass
class PngInfo:
    width: int
    height: int

    @property
    def texture_bytes(self) -> int:
        """What the image takes once decoded for the graphics card, whatever its size on disk."""
        return self.width * self.height * 4


def read_png(path: str) -> PngInfo:
    with open(path, "rb") as handle:
        head = handle.read(24)
    if len(head) < 24 or head[:8] != PNG_SIGNATURE or head[12:16] != b"IHDR":
        raise ValueError("not a PNG file")
    width, height = struct.unpack(">II", head[16:24])
    return PngInfo(width, height)
