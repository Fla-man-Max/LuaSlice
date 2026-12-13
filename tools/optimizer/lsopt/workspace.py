"""The work folder: converted copies, what was decided about each, and the way into a game folder."""

from __future__ import annotations

import hashlib
import os
import shutil
import threading

from . import files

PENDING, APPROVED, REJECTED, FAILED = "pending", "approved", "rejected", "failed"
DECISIONS = {PENDING, APPROVED, REJECTED}


class Workspace:
    def __init__(self, folder: str):
        self.folder = os.path.abspath(folder)
        self.manifest_path = os.path.join(self.folder, "manifest.json")
        self.analysis_path = os.path.join(self.folder, "analysis.json")
        self.perf_path = os.path.join(self.folder, "perf.json")
        self.converted_folder = os.path.join(self.folder, "converted")
        self._lock = threading.Lock()

    def manifest(self) -> dict:
        return files.read_json(self.manifest_path, {"root": None, "items": {}})

    def converted_path(self, relative: str) -> str:
        return files.inside(self.converted_folder, relative)

    def record(self, root: str, relative: str, kind: str, source: str, checks: dict) -> dict:
        """Stores the result of one conversion, replacing an earlier one of the same file."""
        with self._lock:
            manifest = self.manifest()
            root = os.path.abspath(root)
            if manifest["root"] not in (None, root) and manifest["items"]:
                raise SystemExit(
                    f"This work folder holds conversions of {manifest['root']}.\nUse --work to give another folder to {root}."
                )
            manifest["root"] = root

            target = self.converted_path(relative)
            passed = bool(checks["passed"]) and os.path.isfile(target)
            if not passed and os.path.isfile(target):
                os.remove(target)
            item = {
                "path": relative,
                "kind": kind,
                "originalBytes": os.path.getsize(source),
                "originalSha1": files.sha1(source),
                "newBytes": os.path.getsize(target) if passed else None,
                "newSha1": files.sha1(target) if passed else None,
                "checks": checks,
                "status": PENDING if passed else FAILED,
            }
            manifest["items"][relative] = item
            files.write_json(self.manifest_path, manifest)
            return item

    def decide(self, paths: list[str], status: str) -> int:
        """Approves or rejects conversions. One that failed its checks cannot be approved."""
        if status not in DECISIONS:
            raise ValueError(f"unknown decision: {status}")
        with self._lock:
            manifest = self.manifest()
            changed = 0
            for path in paths:
                item = manifest["items"].get(path)
                if item and item["status"] != FAILED:
                    item["status"] = status
                    changed += 1
            files.write_json(self.manifest_path, manifest)
            return changed

    # Putting conversions into a game folder

    def _record_for(self, game_assets: str) -> tuple[str, str]:
        identity = hashlib.sha1(os.path.normcase(os.path.realpath(game_assets)).encode("utf-8")).hexdigest()[:10]
        return os.path.join(self.folder, "backup", identity), os.path.join(self.folder, f"applied-{identity}.json")

    @staticmethod
    def _check_target(game_assets: str) -> None:
        if not os.path.isdir(game_assets):
            raise SystemExit(f"Not a folder: {game_assets}")
        if os.path.isfile(os.path.join(os.path.dirname(os.path.realpath(game_assets)), "project.hxp")):
            raise SystemExit("That is the assets folder of the source code. Apply to a build or a copy of a mod instead.")

    def apply(self, game_assets: str) -> dict:
        """Copies approved conversions over the files they came from, after saving those."""
        self._check_target(game_assets)
        backup_folder, applied_path = self._record_for(game_assets)
        applied = files.read_json(applied_path, {})
        result = {"applied": [], "skipped": []}

        for relative, item in sorted(self.manifest()["items"].items()):
            if item["status"] != APPROVED:
                continue
            target = files.inside(game_assets, relative)
            source = self.converted_path(relative)
            if not os.path.isfile(target) or not os.path.isfile(source):
                result["skipped"].append((relative, "missing"))
                continue
            current = files.sha1(target)
            if current == item["newSha1"]:
                result["skipped"].append((relative, "already applied"))
                continue
            if current != item["originalSha1"]:
                result["skipped"].append((relative, "the game's file is not the one that was converted"))
                continue

            backup = files.inside(backup_folder, relative)
            os.makedirs(os.path.dirname(backup), exist_ok=True)
            shutil.copy2(target, backup)
            applied[relative] = {"originalSha1": current, "newSha1": item["newSha1"]}
            # Recorded before the copy, so `restore` knows about it even if this stops halfway.
            files.write_json(applied_path, applied)
            shutil.copyfile(source, target)
            result["applied"].append(relative)
        return result

    def restore(self, game_assets: str) -> dict:
        """Puts back every file `apply` replaced."""
        self._check_target(game_assets)
        backup_folder, applied_path = self._record_for(game_assets)
        applied = files.read_json(applied_path, {})
        result = {"restored": [], "skipped": []}

        for relative, entry in sorted(applied.items()):
            target = files.inside(game_assets, relative)
            backup = files.inside(backup_folder, relative)
            current = files.sha1(target) if os.path.isfile(target) else None
            if current == entry["originalSha1"]:
                result["restored"].append(relative)
            elif current in (entry["newSha1"], None) and os.path.isfile(backup):
                shutil.copyfile(backup, target)
                result["restored"].append(relative)
            else:
                result["skipped"].append((relative, "changed since it was applied, or the backup is gone"))
                continue
            del applied[relative]
            files.write_json(applied_path, applied)
        return result
