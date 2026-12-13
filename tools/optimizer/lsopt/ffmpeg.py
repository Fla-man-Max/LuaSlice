"""Finds FFmpeg, or downloads a portable copy into the folder the build tools already use."""

from __future__ import annotations

import hashlib
import os
import shutil
import subprocess
import urllib.request
import zipfile

# One of the Windows builds linked from ffmpeg.org. Its checksum is published beside it.
DOWNLOAD_URL = "https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip"
CHECKSUM_URL = DOWNLOAD_URL + ".sha256"


def cache_folder() -> str:
    base = os.environ.get("LOCALAPPDATA") or os.path.expanduser("~/.cache")
    return os.path.join(base, "FNFBuildTools", "ffmpeg")


def find(explicit: str | None = None) -> str | None:
    candidates = [explicit, os.environ.get("FFMPEG"), shutil.which("ffmpeg"), os.path.join(cache_folder(), "ffmpeg.exe")]
    return next((path for path in candidates if path and os.path.isfile(path)), None)


def require(explicit: str | None = None) -> str:
    path = find(explicit)
    if not path:
        raise SystemExit("FFmpeg was not found. Run: python tools/optimizer/optimize.py setup")
    return path


def _open(url: str):
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "lsopt"}), timeout=60)


def download(report=print) -> str:
    """Downloads, checks and unpacks ffmpeg.exe. Windows only; elsewhere install it with the system."""
    if os.name != "nt":
        raise SystemExit("Install FFmpeg with your package manager.")
    folder = cache_folder()
    os.makedirs(folder, exist_ok=True)
    with _open(CHECKSUM_URL) as response:
        expected = response.read().decode("ascii").split()[0].lower()

    archive = os.path.join(folder, "ffmpeg.zip")
    report(f"Downloading {DOWNLOAD_URL}")
    digest = hashlib.sha256()
    with _open(DOWNLOAD_URL) as response, open(archive, "wb") as handle:
        for block in iter(lambda: response.read(1 << 20), b""):
            digest.update(block)
            handle.write(block)
    if digest.hexdigest() != expected:
        os.remove(archive)
        raise SystemExit("The download does not match its published checksum, so it was deleted.")
    report(f"Checksum matches: {expected}")

    # Only the program itself is taken out, under a name chosen here.
    with zipfile.ZipFile(archive) as package:
        member = next(name for name in package.namelist() if name.endswith("/bin/ffmpeg.exe"))
        target = os.path.join(folder, "ffmpeg.exe")
        with package.open(member) as source, open(target, "wb") as handle:
            shutil.copyfileobj(source, handle)
    os.remove(archive)
    return target


def run(program: str, arguments: list[str]) -> bytes:
    result = subprocess.run([program, "-hide_banner", "-nostdin", "-v", "error", *arguments], capture_output=True)
    if result.returncode != 0:
        raise RuntimeError(result.stderr.decode("utf-8", "replace").strip() or f"FFmpeg exited with {result.returncode}")
    return result.stdout
