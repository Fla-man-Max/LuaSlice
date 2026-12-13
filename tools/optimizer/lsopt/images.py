"""Makes PNG files smaller without changing a single pixel.

Only the compression is redone: the filtered image data that is compressed stays byte for byte the
same, so the picture cannot change. Text and timestamp chunks are dropped.
"""

from __future__ import annotations

import os
import struct
import zlib

from .media import PNG_SIGNATURE

DROPPED_CHUNKS = {b"tEXt", b"zTXt", b"iTXt", b"tIME"}

MINIMUM_SAVING_BYTES = 1024
MINIMUM_SAVING = 0.03


def read_chunks(data: bytes) -> list[tuple[bytes, bytes]]:
    if data[:8] != PNG_SIGNATURE:
        raise ValueError("not a PNG file")
    chunks, position = [], 8
    while position + 12 <= len(data):
        length = struct.unpack_from(">I", data, position)[0]
        kind = data[position + 4 : position + 8]
        body = data[position + 8 : position + 8 + length]
        if len(body) != length:
            raise ValueError("truncated PNG file")
        chunks.append((kind, body))
        position += 12 + length
        if kind == b"IEND":
            return chunks
    raise ValueError("PNG file without an end")


def write_chunks(chunks: list[tuple[bytes, bytes]]) -> bytes:
    parts = [PNG_SIGNATURE]
    for kind, body in chunks:
        parts += [struct.pack(">I", len(body)), kind, body, struct.pack(">I", zlib.crc32(kind + body))]
    return b"".join(parts)


def pixel_stream(data: bytes) -> bytes:
    """The decompressed image data, which together with the header decides every pixel."""
    return zlib.decompress(b"".join(body for kind, body in read_chunks(data) if kind == b"IDAT"))


def recompress(data: bytes) -> bytes:
    chunks = read_chunks(data)
    if any(kind == b"acTL" for kind, _body in chunks):
        raise ValueError("animated PNG, left as it is")

    compressor = zlib.compressobj(9, zlib.DEFLATED, 15, 9)
    packed = compressor.compress(pixel_stream(data)) + compressor.flush()

    result, wrote_data = [], False
    for kind, body in chunks:
        if kind in DROPPED_CHUNKS:
            continue
        if kind == b"IDAT":
            if not wrote_data:
                result.append((kind, packed))
                wrote_data = True
            continue
        result.append((kind, body))
    return write_chunks(result)


def verify(original: bytes, converted: bytes) -> list[str]:
    """Returns what differs that must not."""
    def essential(data: bytes):
        return [(k, b) for k, b in read_chunks(data) if k != b"IDAT" and k not in DROPPED_CHUNKS]

    failures = []
    if essential(original) != essential(converted):
        failures.append("the header or color information changed")
    if pixel_stream(original) != pixel_stream(converted):
        failures.append("the image data changed")
    return failures


def optimize_file(source: str, target: str) -> dict:
    with open(source, "rb") as handle:
        original = handle.read()
    converted = recompress(original)
    failures = verify(original, converted)
    saved = len(original) - len(converted)
    if saved < max(MINIMUM_SAVING_BYTES, len(original) * MINIMUM_SAVING):
        failures.append("saves too little to be worth replacing")
    if not failures:
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(target, "wb") as handle:
            handle.write(converted)
    return {"passed": not failures, "failures": failures, "newBytes": len(converted)}
