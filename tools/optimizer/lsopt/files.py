"""Small file helpers shared by the other modules."""

from __future__ import annotations

import hashlib
import json
import os
from typing import Any, Iterator


def walk(root: str) -> Iterator[tuple[str, str]]:
    """Yields (relative path with forward slashes, full path) for every file, in a stable order."""
    for folder, folders, names in os.walk(root):
        folders.sort()
        for name in sorted(names):
            full = os.path.join(folder, name)
            yield os.path.relpath(full, root).replace(os.sep, "/"), full


def sha1(path: str) -> str:
    digest = hashlib.sha1()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def inside(root: str, relative: str) -> str:
    """Joins a relative path to a folder, refusing anything that would leave it."""
    root = os.path.realpath(root)
    full = os.path.realpath(os.path.join(root, relative))
    if full != root and not full.startswith(root + os.sep):
        raise ValueError(f"path leaves its folder: {relative}")
    return full


def read_json(path: str, fallback: Any = None) -> Any:
    try:
        with open(path, "r", encoding="utf-8") as handle:
            return json.load(handle)
    except FileNotFoundError:
        return fallback


def write_json(path: str, value: Any) -> None:
    """Writes through a temporary file, so an interrupted run never leaves half a file."""
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    temporary = path + ".tmp"
    with open(temporary, "w", encoding="utf-8") as handle:
        json.dump(value, handle, indent=1)
    os.replace(temporary, path)
