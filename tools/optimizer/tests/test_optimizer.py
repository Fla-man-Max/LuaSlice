"""Run with: python -m unittest discover -s tools/optimizer/tests -v

The audio tests need FFmpeg (`optimize.py setup`) and are skipped without it.
"""

import json
import os
import struct
import sys
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
import zlib

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from lsopt import analyze, audio, ffmpeg, files, images, media, perf, server  # noqa: E402
from lsopt.workspace import APPROVED, FAILED, PENDING, Workspace  # noqa: E402


def write(path: str, data: bytes) -> str:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as handle:
        handle.write(data)
    return path


def read(path: str) -> bytes:
    with open(path, "rb") as handle:
        return handle.read()


def make_png(width: int, height: int, level: int = 0) -> bytes:
    rows = b"".join(b"\x00" + bytes((x * 7 + y) % 256 for x in range(width * 4)) for y in range(height))
    return images.write_chunks(
        [
            (b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)),
            (b"gAMA", struct.pack(">I", 45455)),
            (b"tEXt", b"Software\x00something long enough to matter" * 20),
            (b"IDAT", zlib.compress(rows, level)),
            (b"IEND", b""),
        ]
    )


class Folder(unittest.TestCase):
    def setUp(self):
        self._temporary = tempfile.TemporaryDirectory()
        self.root = self._temporary.name

    def tearDown(self):
        self._temporary.cleanup()

    def path(self, *parts):
        return os.path.join(self.root, *parts)


class ImageTests(Folder):
    def test_recompression_keeps_the_pixels(self):
        original = make_png(64, 64)
        converted = images.recompress(original)
        self.assertLess(len(converted), len(original))
        self.assertEqual(images.pixel_stream(converted), images.pixel_stream(original))
        self.assertEqual(images.verify(original, converted), [])
        kinds = [kind for kind, _ in images.read_chunks(converted)]
        self.assertIn(b"gAMA", kinds)
        self.assertNotIn(b"tEXt", kinds)

    def test_verification_notices_a_change(self):
        self.assertTrue(images.verify(make_png(8, 8), make_png(8, 9)))

    def test_small_gains_are_not_kept(self):
        source = write(self.path("a.png"), images.recompress(make_png(8, 8)))
        result = images.optimize_file(source, self.path("out", "a.png"))
        self.assertFalse(result["passed"])
        self.assertFalse(os.path.exists(self.path("out", "a.png")))

    def test_size_is_read_from_the_header(self):
        info = media.read_png(write(self.path("b.png"), make_png(300, 20)))
        self.assertEqual((info.width, info.height, info.texture_bytes), (300, 20, 24000))


class AnalysisTests(Folder):
    def test_totals_duplicates_and_unreadable_files(self):
        write(self.path("images", "a.png"), make_png(16, 16))
        write(self.path("images", "copy.png"), make_png(16, 16))
        write(self.path("data", "x.json"), b"{}")
        write(self.path("sounds", "broken.ogg"), b"not a sound")
        report = analyze.analyze(self.root)
        self.assertEqual(report["categories"]["image"]["files"], 2)
        self.assertEqual(report["duplicateSummary"]["groups"], 1)
        self.assertEqual(report["imageSummary"]["textureBytes"], 2048)
        self.assertEqual([p["path"] for p in report["problems"]], ["sounds/broken.ogg"])


class WorkspaceTests(Folder):
    def setUp(self):
        super().setUp()
        self.assets = self.path("game", "assets")
        write(self.path("game", "assets", "music", "a.ogg"), b"original a")
        write(self.path("game", "assets", "music", "b.ogg"), b"original b")
        self.work = Workspace(self.path("work"))

    def convert(self, relative, content, passed=True):
        write(self.work.converted_path(relative), content)
        return self.work.record(self.assets, relative, "audio", files.inside(self.assets, relative), {"passed": passed, "failures": []})

    def test_a_failed_conversion_cannot_be_approved(self):
        item = self.convert("music/a.ogg", b"small", passed=False)
        self.assertEqual(item["status"], FAILED)
        self.assertEqual(self.work.decide(["music/a.ogg"], APPROVED), 0)
        self.assertFalse(os.path.exists(self.work.converted_path("music/a.ogg")))

    def test_only_approved_files_are_applied_and_restore_undoes_it(self):
        self.assertEqual(self.convert("music/a.ogg", b"small a")["status"], PENDING)
        self.convert("music/b.ogg", b"small b")
        self.work.decide(["music/a.ogg"], APPROVED)

        self.assertEqual(self.work.apply(self.assets)["applied"], ["music/a.ogg"])
        self.assertEqual(read(self.path("game", "assets", "music", "a.ogg")), b"small a")
        self.assertEqual(read(self.path("game", "assets", "music", "b.ogg")), b"original b")
        # A second run must not save the converted file over the backup.
        self.assertEqual(self.work.apply(self.assets)["applied"], [])

        self.assertEqual(self.work.restore(self.assets)["restored"], ["music/a.ogg"])
        self.assertEqual(read(self.path("game", "assets", "music", "a.ogg")), b"original a")

    def test_a_file_that_changed_is_left_alone(self):
        self.convert("music/a.ogg", b"small a")
        self.work.decide(["music/a.ogg"], APPROVED)
        write(self.path("game", "assets", "music", "a.ogg"), b"someone else's new version")
        result = self.work.apply(self.assets)
        self.assertEqual(result["applied"], [])
        self.assertEqual(read(self.path("game", "assets", "music", "a.ogg")), b"someone else's new version")

    def test_restore_keeps_a_later_edit(self):
        self.convert("music/a.ogg", b"small a")
        self.work.decide(["music/a.ogg"], APPROVED)
        self.work.apply(self.assets)
        write(self.path("game", "assets", "music", "a.ogg"), b"edited afterwards")
        self.assertEqual(self.work.restore(self.assets)["restored"], [])
        self.assertEqual(read(self.path("game", "assets", "music", "a.ogg")), b"edited afterwards")

    def test_the_source_assets_are_refused(self):
        write(self.path("game", "project.hxp"), b"")
        with self.assertRaises(SystemExit):
            self.work.apply(self.assets)

    def test_paths_cannot_leave_their_folder(self):
        for bad in ("../outside", "music/../../outside", os.path.abspath(self.path("outside"))):
            with self.assertRaises(ValueError):
                files.inside(self.assets, bad)


class PerformanceTests(Folder):
    def test_summary_separates_loading_from_stutters(self):
        lines = [
            {"type": "start", "targetFps": 60, "spikeMs": 41.7},
            {"type": "state", "t": 0.0, "state": "PlayState", "song": "bopeebo"},
            {"type": "spike", "t": 1.0, "ms": 900, "state": "PlayState", "song": "bopeebo", "playing": False, "loads": []},
        ]
        for second in range(2, 14):
            lines.append({"type": "second", "t": float(second), "frames": 40, "fps": 40, "avgMs": 25, "p95Ms": 30, "maxMs": 35,
                          "taskMB": 500 + second, "state": "PlayState", "song": "bopeebo"})
        lines += [
            {"type": "load", "t": 8.0, "kind": "image", "path": "late.png", "ms": 80, "state": "PlayState", "song": "bopeebo", "playing": True},
            {"type": "load", "t": 8.5, "kind": "image", "path": "countdown.png", "ms": 5, "state": "PlayState", "song": "bopeebo", "playing": False},
            {"type": "spike", "t": 8.1, "ms": 95, "state": "PlayState", "song": "bopeebo", "playing": True,
             "loads": [{"kind": "image", "path": "late.png", "ms": 80}, {"kind": "texture", "path": "late.png"}]},
            {"type": "texture", "t": 8.0, "path": "late.png", "state": "PlayState", "song": "bopeebo", "playing": True},
            {"type": "texture", "t": 8.2, "path": "quiet.png", "state": "PlayState", "song": "bopeebo", "playing": True},
            {"type": "textures", "t": 9.0, "state": "PlayState", "song": "bopeebo", "totalMB": 300,
             "largest": [{"key": "big.png", "width": 8192, "height": 4096, "mb": 128}]},
        ]
        log = write(self.path("log.jsonl"), ("\n".join(json.dumps(l) for l in lines) + '\n{"type": "sec').encode())
        summary = perf.summarize(perf.read_log(log))

        self.assertEqual((summary["stutterCount"], summary["loadingSpikes"]), (1, 1))
        self.assertEqual([l["path"] for l in summary["songLoads"]], ["late.png"])
        self.assertEqual(summary["stutters"][0]["loads"], [{"kind": "image", "path": "late.png", "ms": 80}])
        self.assertIn("1 images entered memory during a song without a timed load", [f["title"] for f in summary["findings"]])
        scene = summary["scenes"][0]
        # The first seconds of the screen are loading, so 11 of the 12 recorded seconds count.
        self.assertEqual((scene["seconds"], scene["averageFps"], scene["peakTextureMB"]), (11, 40.0, 300))
        self.assertEqual(scene["peakMemoryMB"], 513)
        titles = " | ".join(f["title"] for f in summary["findings"])
        for expected in ("1 stutters during songs", "1 files were loaded", "larger than 4096", "below the frame rate"):
            self.assertIn(expected, titles)
        self.assertFalse(summary["endedCleanly"])

    def test_a_quiet_log_says_so(self):
        summary = perf.summarize([{"type": "start"}, {"type": "end", "t": 3}])
        self.assertEqual(summary["findings"][0]["level"], "good")


class ServerTests(Folder):
    def setUp(self):
        super().setUp()
        self.assets = self.path("assets")
        write(self.path("assets", "a.ogg"), b"0123456789")
        write(self.path("secret.txt"), b"private")
        self.work = Workspace(self.path("work"))
        write(self.work.converted_path("a.ogg"), b"abcde")
        self.work.record(self.assets, "a.ogg", "audio", self.path("assets", "a.ogg"), {"passed": True, "failures": []})
        self.server = server.create_server(self.work, 0)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.address = f"http://127.0.0.1:{self.server.server_address[1]}"

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        super().tearDown()

    def request(self, url, headers=None, data=None):
        try:
            with urllib.request.urlopen(urllib.request.Request(self.address + url, data=data, headers=headers or {}), timeout=10) as reply:
                return reply.status, reply.read(), dict(reply.headers)
        except urllib.error.HTTPError as error:
            with error:
                return error.code, error.read(), dict(error.headers)

    def test_page_state_and_audio(self):
        status, body, headers = self.request("/")
        self.assertEqual(status, 200)
        self.assertIn(self.server.token.encode(), body)
        self.assertIn("default-src 'self'", headers["Content-Security-Policy"])
        self.assertEqual(self.request("/api/audio?path=a.ogg&version=original")[1], b"0123456789")
        self.assertEqual(self.request("/api/audio?path=a.ogg&version=converted")[1], b"abcde")
        status, body, headers = self.request("/api/audio?path=a.ogg&version=original", {"Range": "bytes=2-4"})
        self.assertEqual((status, body, headers["Content-Range"]), (206, b"234", "bytes 2-4/10"))

    def test_only_listed_audio_can_be_read(self):
        for url in ("/api/audio?path=../secret.txt&version=original", "/api/audio?path=a.ogg&version=other",
                    "/../secret.txt", "/api/audio?path=missing.ogg&version=original"):
            self.assertEqual(self.request(url)[0], 404, url)

    def test_other_hosts_and_missing_tokens_are_refused(self):
        self.assertEqual(self.request("/api/state", {"Host": "example.com"})[0], 403)
        decision = json.dumps({"paths": ["a.ogg"], "status": "approved"}).encode()
        self.assertEqual(self.request("/api/decision", {"Content-Type": "application/json"}, decision)[0], 403)
        self.assertEqual(self.work.manifest()["items"]["a.ogg"]["status"], PENDING)
        headers = {"X-Optimizer-Token": self.server.token}
        self.assertEqual(self.request("/api/decision", headers, decision)[0], 200)
        self.assertEqual(self.work.manifest()["items"]["a.ogg"]["status"], APPROVED)
        self.assertEqual(self.request("/api/decision", headers, b'{"paths": "a.ogg", "status": "approved"}')[0], 400)
        self.assertEqual(self.request("/api/decision", headers, b'{"paths": [], "status": "failed"}')[0], 400)


@unittest.skipUnless(ffmpeg.find(), "FFmpeg is not installed")
class AudioTests(Folder):
    def setUp(self):
        super().setUp()
        self.program = ffmpeg.find()
        # Noise that changes over time has a single position where two copies line up.
        self.source = self.path("source.ogg")
        ffmpeg.run(self.program, ["-f", "lavfi", "-i", "anoisesrc=d=6:c=pink:r=44100:a=0.4:seed=7", "-ac", "2",
                                  "-metadata:s:a", "LOOPSTART=1234", "-c:a", "libvorbis", "-b:a", "450k", self.source])

    def test_header_reading_matches_the_decoder(self):
        info = media.read_ogg(self.source)
        self.assertEqual((info.channels, info.sample_rate), (2, 44100))
        self.assertEqual(info.samples * info.channels, len(audio.decode(self.program, self.source)))

    def test_a_conversion_stays_in_time(self):
        target = self.path("out", "source.ogg")
        audio.encode(self.program, self.source, target, 128)
        result = audio.verify(self.program, self.source, target)
        self.assertEqual(result["failures"], [])
        self.assertEqual(result["offsetSamples"], 0)
        self.assertLess(result["kbpsAfter"], result["kbpsBefore"])
        self.assertIn(b"LOOPSTART=1234", read(target)[:8192])

    def test_moved_audio_is_rejected(self):
        # The same length, but everything 100 samples later.
        target = self.path("late.ogg")
        ffmpeg.run(self.program, ["-i", self.source, "-af", "adelay=100S:all=1,atrim=end_sample=264600", "-c:a", "libvorbis", "-q:a", "4", target])
        result = audio.verify(self.program, self.source, target)
        self.assertEqual(result["offsetSamples"], 100)
        self.assertFalse(result["passed"])

    def test_shortened_audio_is_rejected(self):
        target = self.path("short.ogg")
        ffmpeg.run(self.program, ["-i", self.source, "-t", "5.9", "-c:a", "libvorbis", "-q:a", "4", target])
        result = audio.verify(self.program, self.source, target)
        self.assertTrue(any("length changed" in failure for failure in result["failures"]))


if __name__ == "__main__":
    unittest.main()
