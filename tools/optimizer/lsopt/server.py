"""Serves the dashboard to this computer only.

The page can read the reports, play an original beside its converted copy, and approve or reject
conversions. Nothing else on the network can reach it, and other web pages open in the browser cannot
use it: requests must name this address as their host, and changes need a token only the page has.
"""

from __future__ import annotations

import json
import os
import re
import secrets
import webbrowser
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

from . import files
from .workspace import DECISIONS, Workspace

WEB = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "web")

PAGES = {
    "/": ("index.html", "text/html; charset=utf-8"),
    "/app.js": ("app.js", "text/javascript; charset=utf-8"),
    "/charts.js": ("charts.js", "text/javascript; charset=utf-8"),
    "/style.css": ("style.css", "text/css; charset=utf-8"),
}

AUDIO_TYPE = "audio/ogg"
MAXIMUM_REQUEST = 1 << 20


def parse_range(header: str | None, size: int) -> tuple[int, int] | None:
    """The first and last byte asked for. The browser needs this to jump inside a song."""
    match = re.fullmatch(r"bytes=(\d*)-(\d*)", header or "")
    if not match or match.group(1) == match.group(2) == "":
        return None
    if match.group(1) == "":
        start, end = max(0, size - int(match.group(2))), size - 1
    else:
        start = int(match.group(1))
        end = min(size - 1, int(match.group(2))) if match.group(2) else size - 1
    return (start, end) if 0 <= start <= end < size else None


def audio_file(work: Workspace, path: str, version: str) -> str | None:
    """The file behind a listed audio conversion. Only paths in the list can be asked for."""
    manifest = work.manifest()
    item = manifest["items"].get(path)
    if not item or item["kind"] != "audio" or not manifest["root"]:
        return None
    if version == "converted":
        full = work.converted_path(path)
    elif version == "original":
        full = files.inside(manifest["root"], path)
    else:
        return None
    return full if os.path.isfile(full) else None


def create_server(work: Workspace, port: int) -> ThreadingHTTPServer:
    token = secrets.token_urlsafe(24)

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, format: str, *args) -> None:
            pass

        def allowed_host(self) -> bool:
            own = self.server.server_address[1]
            return self.headers.get("Host") in (f"127.0.0.1:{own}", f"localhost:{own}")

        def send(self, body: bytes, content_type: str, status: int = HTTPStatus.OK, extra: dict | None = None) -> None:
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Content-Security-Policy", "default-src 'self'; frame-ancestors 'none'")
            for name, value in (extra or {}).items():
                self.send_header(name, value)
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(body)

        def fail(self, status: HTTPStatus) -> None:
            self.send(status.phrase.encode(), "text/plain; charset=utf-8", status)

        def send_json(self, value) -> None:
            self.send(json.dumps(value).encode("utf-8"), "application/json; charset=utf-8")

        def do_GET(self) -> None:
            if not self.allowed_host():
                return self.fail(HTTPStatus.FORBIDDEN)
            url = urlsplit(self.path)
            if url.path in PAGES:
                name, content_type = PAGES[url.path]
                with open(os.path.join(WEB, name), "rb") as handle:
                    body = handle.read()
                return self.send(body.replace(b"__TOKEN__", token.encode()) if name == "index.html" else body, content_type)
            if url.path == "/api/state":
                return self.send_json(
                    {
                        "analysis": files.read_json(work.analysis_path),
                        "conversions": work.manifest(),
                        "performance": files.read_json(work.perf_path),
                    }
                )
            if url.path == "/api/audio":
                return self.send_audio(parse_qs(url.query))
            self.fail(HTTPStatus.NOT_FOUND)

        def send_audio(self, query: dict) -> None:
            try:
                full = audio_file(work, query.get("path", [""])[0], query.get("version", [""])[0])
            except ValueError:
                full = None
            if not full:
                return self.fail(HTTPStatus.NOT_FOUND)

            size = os.path.getsize(full)
            wanted = parse_range(self.headers.get("Range"), size)
            start, end = wanted or (0, size - 1)
            with open(full, "rb") as handle:
                handle.seek(start)
                body = handle.read(end - start + 1)
            extra = {"Accept-Ranges": "bytes"}
            if wanted:
                extra["Content-Range"] = f"bytes {start}-{end}/{size}"
            try:
                self.send(body, AUDIO_TYPE, HTTPStatus.PARTIAL_CONTENT if wanted else HTTPStatus.OK, extra)
            except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
                # The player gave up on this request, which it does when it jumps.
                pass

        def do_POST(self) -> None:
            if not self.allowed_host() or not secrets.compare_digest(self.headers.get("X-Optimizer-Token", ""), token):
                return self.fail(HTTPStatus.FORBIDDEN)
            if self.path != "/api/decision":
                return self.fail(HTTPStatus.NOT_FOUND)
            try:
                length = int(self.headers.get("Content-Length", "0"))
                if not 0 < length <= MAXIMUM_REQUEST:
                    raise ValueError("bad length")
                request = json.loads(self.rfile.read(length))
                paths, status = request["paths"], request["status"]
                if status not in DECISIONS or not isinstance(paths, list) or not all(isinstance(p, str) for p in paths):
                    raise ValueError("bad decision")
            except (ValueError, KeyError, TypeError):
                return self.fail(HTTPStatus.BAD_REQUEST)
            self.send_json({"changed": work.decide(paths, status)})

    server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    server.token = token
    return server


def serve(work: Workspace, port: int, open_browser: bool = True) -> None:
    server = create_server(work, port)
    address = f"http://127.0.0.1:{server.server_address[1]}/"
    print(f"Dashboard: {address}\nPress Ctrl+C to stop.")
    if open_browser:
        webbrowser.open(address)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
