#!/usr/bin/env python3
"""LuaSlice optimizer. Run `python tools/optimizer/optimize.py --help`."""

from __future__ import annotations

import argparse
import concurrent.futures
import glob
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from lsopt import analyze, audio, ffmpeg, files, images, perf  # noqa: E402
from lsopt.workspace import APPROVED, FAILED, PENDING, REJECTED, Workspace  # noqa: E402

PROJECT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GAME = os.path.join(PROJECT, "export", "release", "windows", "bin")
DEFAULT_ASSETS = os.path.join(GAME, "assets")
DEFAULT_WORK = os.path.join(PROJECT, ".work", "optimizer")


def megabytes(value: float) -> str:
    return f"{value / 1048576:,.1f} MB"


def run_analyze(args, work: Workspace) -> None:
    report = analyze.analyze(args.assets, args.kbps)
    files.write_json(work.analysis_path, report)
    print(f"{report['root']}: {megabytes(report['totalBytes'])}")
    for name, entry in sorted(report["categories"].items(), key=lambda item: -item[1]["bytes"]):
        print(f"  {name:8} {entry['files']:5} files  {megabytes(entry['bytes'])}")
    summary = report["audioSummary"]
    print(
        f"Audio above {int(args.kbps * 1.25)} kbps: {summary['candidates']} of {summary['files']} files, "
        f"{megabytes(summary['candidateBytes'])}. Estimated saving at {args.kbps} kbps: {megabytes(summary['estimatedSaving'])}"
    )
    print(
        f"Images: {megabytes(report['imageSummary']['textureBytes'])} if all were decoded at once, "
        f"{report['imageSummary']['overLimit']} larger than 4096 px"
    )
    print(f"Duplicated files: {megabytes(report['duplicateSummary']['wasted'])} repeated")
    if report["problems"]:
        print(f"{len(report['problems'])} files could not be read; see the report.")


def selected(args, extension: str, wanted) -> list[str]:
    """The files of one type to convert, largest first."""
    paths = [
        (os.path.getsize(full), relative, full)
        for relative, full in files.walk(args.assets)
        if relative.lower().endswith(extension) and (not args.only or any(part.lower() in relative.lower() for part in args.only))
    ]
    paths.sort(key=lambda entry: (-entry[0], entry[1]))
    result = [relative for _size, relative, full in paths if wanted(full)]
    return result[: args.limit] if args.limit else result


def convert_one(job: tuple) -> tuple[str, dict]:
    """Runs in a worker process: encodes one file and checks the result."""
    program, source, target, relative, kbps = job
    try:
        audio.encode(program, source, target, kbps)
        checks = audio.verify(program, source, target)
        checks["targetKbps"] = kbps
    except Exception as error:  # One broken file must not stop the others.
        checks = {"passed": False, "failures": [str(error)]}
    return relative, checks


def run_audio(args, work: Workspace) -> None:
    program = ffmpeg.require(args.ffmpeg)
    audio.quality_for(args.kbps)

    def worth_it(full: str) -> bool:
        try:
            return analyze.audio_candidate(analyze.media.read_ogg(full), args.kbps)
        except ValueError:
            return False

    chosen = selected(args, ".ogg", worth_it)
    if not chosen:
        print("No audio file is worth converting with these options.")
        return
    jobs = [(program, files.inside(args.assets, r), work.converted_path(r), r, args.kbps) for r in chosen]
    print(f"Converting {len(jobs)} files to about {args.kbps} kbps with {args.jobs} workers.")

    saved = failed = 0
    with concurrent.futures.ProcessPoolExecutor(max_workers=args.jobs) as pool:
        for number, (relative, checks) in enumerate(pool.map(convert_one, jobs), 1):
            item = work.record(args.assets, relative, "audio", files.inside(args.assets, relative), checks)
            if item["status"] == FAILED:
                failed += 1
                print(f"[{number}/{len(jobs)}] REJECTED {relative}: {'; '.join(item['checks']['failures'])}", flush=True)
            else:
                saved += item["originalBytes"] - item["newBytes"]
                print(
                    f"[{number}/{len(jobs)}] ok {relative}: {megabytes(item['originalBytes'])} -> "
                    f"{megabytes(item['newBytes'])}, offset {checks['offsetSamples']}, {checks['snrDb']} dB",
                    flush=True,
                )
    print(f"{len(jobs) - failed} passed every check, saving {megabytes(saved)}. {failed} were rejected.")
    print("Nothing changed in the game. Listen with `serve`, approve, then `apply`.")


def run_images(args, work: Workspace) -> None:
    chosen = selected(args, ".png", lambda _full: True)
    print(f"Recompressing {len(chosen)} PNG files without changing pixels.")
    saved = kept = 0
    for number, relative in enumerate(chosen, 1):
        source = files.inside(args.assets, relative)
        try:
            checks = images.optimize_file(source, work.converted_path(relative))
        except (ValueError, OSError, images.zlib.error) as error:
            checks = {"passed": False, "failures": [str(error)]}
        if checks["passed"]:
            item = work.record(args.assets, relative, "image", source, checks)
            saved += item["originalBytes"] - item["newBytes"]
            kept += 1
        if number % 100 == 0:
            print(f"  {number}/{len(chosen)}", flush=True)
    print(f"{kept} files can be made smaller, saving {megabytes(saved)}. The rest stay as they are.")


def run_decide(args, work: Workspace, status: str) -> None:
    items = work.manifest()["items"]
    paths = [
        path
        for path, item in items.items()
        if item["status"] != FAILED
        and (args.kind is None or item["kind"] == args.kind)
        and (not args.only or any(part.lower() in path.lower() for part in args.only))
    ]
    print(f"{work.decide(paths, status)} conversions marked as {status}.")


def run_apply(args, work: Workspace, restore: bool) -> None:
    target = os.path.join(args.game, "assets") if os.path.isdir(os.path.join(args.game, "assets")) else args.game
    result = work.restore(target) if restore else work.apply(target)
    done = result["restored" if restore else "applied"]
    print(f"{len(done)} files {'restored' if restore else 'applied'} in {target}")
    for path, reason in result["skipped"]:
        print(f"  skipped {path}: {reason}")


def newest_log(game: str) -> str | None:
    logs = glob.glob(os.path.join(game, "perf-logs", "*.jsonl"))
    return max(logs, key=os.path.getmtime) if logs else None


def run_perf(args, work: Workspace, log: str | None = None) -> None:
    log = log or args.log or newest_log(args.game)
    if not log:
        raise SystemExit("No performance log found. Record one with: python tools/optimizer/optimize.py record")
    summary = perf.summarize(perf.read_log(log))
    summary["log"] = os.path.abspath(log)
    files.write_json(work.perf_path, summary)
    print(f"{log}: {summary['durationSeconds']} s recorded")
    for scene in summary["scenes"]:
        if scene["seconds"]:
            print(
                f"  {scene['name']}: {scene['averageFps']} FPS, 95% of frames under {scene['typicalP95Ms']} ms, "
                f"{scene['stutters']} stutters, {scene['peakMemoryMB']:.0f} MB of memory, "
                f"{scene['peakTextureMB']:.0f} MB of textures"
            )
    for finding in summary["findings"]:
        print(f"* {finding['title']}\n    {finding['detail']}")


def run_record(args, work: Workspace) -> None:
    program = os.path.join(args.game, "LuaSlice.exe" if os.name == "nt" else "LuaSlice")
    if not os.path.isfile(program):
        raise SystemExit(f"Game not found: {program}. Build it first, or use --game.")
    before = newest_log(args.game)
    print("Play what you want to measure, then close the game.")
    subprocess.run([program, "--perf-log"], cwd=args.game, check=False)
    log = newest_log(args.game)
    if log is None or log == before:
        raise SystemExit("The game wrote no log. Is it a build that includes the performance recorder?")
    run_perf(args, work, log)


def run_serve(args, work: Workspace) -> None:
    from lsopt import server

    server.serve(work, args.port, open_browser=not args.no_browser)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Measure and shrink LuaSlice builds and mods.")
    parser.add_argument("--work", default=DEFAULT_WORK, help="folder for reports and converted files")
    commands = parser.add_subparsers(dest="command", required=True)

    def command(name: str, help_text: str) -> argparse.ArgumentParser:
        return commands.add_parser(name, help=help_text)

    def assets_options(sub: argparse.ArgumentParser, kbps: bool = True) -> None:
        sub.add_argument("--assets", default=DEFAULT_ASSETS, help="assets folder or mod folder to read")
        if kbps:
            sub.add_argument("--kbps", type=int, default=192, help="target audio bitrate")

    def filters(sub: argparse.ArgumentParser) -> None:
        sub.add_argument("--only", action="append", help="only paths containing this text (repeatable)")

    command("setup", "download FFmpeg, needed to convert audio")
    assets_options(command("analyze", "measure an assets folder; changes nothing"))

    sub = command("audio", "make smaller copies of high bitrate music")
    assets_options(sub)
    filters(sub)
    sub.add_argument("--limit", type=int, help="convert at most this many, largest first")
    sub.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 2) // 2))
    sub.add_argument("--ffmpeg", help="path to ffmpeg")

    sub = command("images", "make smaller PNG copies with identical pixels")
    assets_options(sub, kbps=False)
    filters(sub)
    sub.add_argument("--limit", type=int)

    for name, help_text in (("approve", "approve conversions"), ("reject", "reject conversions"), ("reset", "undo decisions")):
        sub = command(name, help_text)
        filters(sub)
        sub.add_argument("--kind", choices=["audio", "image"])

    for name, help_text in (("apply", "put approved copies into a game folder, with backups"),
                            ("restore", "undo apply")):
        command(name, help_text).add_argument("--game", default=GAME, help="game or mod folder")

    sub = command("record", "run the game with the performance recorder, then report")
    sub.add_argument("--game", default=GAME)

    sub = command("perf", "report on a performance log")
    sub.add_argument("log", nargs="?")
    sub.add_argument("--game", default=GAME)

    sub = command("serve", "open the dashboard in the browser")
    sub.add_argument("--port", type=int, default=8765)
    sub.add_argument("--no-browser", action="store_true")
    return parser


def main(argv: list[str] | None = None) -> None:
    args = build_parser().parse_args(argv)
    work = Workspace(args.work)
    if args.command == "setup":
        print(f"FFmpeg is ready: {ffmpeg.find() or ffmpeg.download()}")
    elif args.command == "analyze":
        run_analyze(args, work)
    elif args.command == "audio":
        run_audio(args, work)
    elif args.command == "images":
        run_images(args, work)
    elif args.command in ("approve", "reject", "reset"):
        run_decide(args, work, {"approve": APPROVED, "reject": REJECTED, "reset": PENDING}[args.command])
    elif args.command in ("apply", "restore"):
        run_apply(args, work, args.command == "restore")
    elif args.command == "record":
        run_record(args, work)
    elif args.command == "perf":
        run_perf(args, work)
    elif args.command == "serve":
        run_serve(args, work)


if __name__ == "__main__":
    main()
