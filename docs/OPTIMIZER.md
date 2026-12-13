# Optimizer

`tools/optimizer/` measures a build or a mod, makes smaller copies of its audio and images, and reports how the game performs. The Python side uses only the standard library, and the dashboard is plain JavaScript, so there is nothing to `pip install` or `npm install`.

**No original file is ever changed.** Converted copies go to `.work/optimizer/`. Only `apply` writes into a game folder, and it keeps a backup of every file it replaces.

All commands are run from the project folder:

```
python tools/optimizer/optimize.py <command>
```

| Command | What it does |
| --- | --- |
| `analyze` | Measures the assets: size by kind, audio bitrates, texture sizes, repeated files. Only reads. |
| `setup` | Downloads a portable FFmpeg, checks its published SHA-256 and keeps it in `%LOCALAPPDATA%\FNFBuildTools`. Windows only; elsewhere install FFmpeg with the system. |
| `audio` | Makes copies of music well above the target bitrate (`--kbps`, default 192). |
| `images` | Compresses PNG files again, without changing a pixel. |
| `serve` | Opens the dashboard: sizes, listening and approving, performance and memory. |
| `approve`, `reject`, `reset` | The same decisions from the command line. |
| `apply`, `restore` | Puts approved copies into a game folder, and takes them out again. |
| `record` | Runs the game with the performance recorder, then reports. |
| `perf` | Reports on a log recorded earlier. |

By default the commands read `export/release/windows/bin`. Use `--assets <folder>` to measure or convert a mod, `--game <folder>` for another game folder, and `--only <text>` (repeatable) or `--limit <n>` to convert part of it. A work folder holds the conversions of one assets folder; give `--work <folder>`, before the command, for another.

## Smaller audio

```
python tools/optimizer/optimize.py setup
python tools/optimizer/optimize.py audio --only gameplay/songs/spookeez/
python tools/optimizer/optimize.py serve
python tools/optimizer/optimize.py apply
```

A converted file is offered for approval only if all of these hold:

- it decodes to **exactly as many samples** as the original, with the same channels and sample rate;
- its audio **has not moved**: the two waveforms line up at an offset of 0 samples, searched up to 512 samples each way;
- it is at least 15% smaller.

That keeps notes in time with the music. **It says nothing about how it sounds.** Re-encoding lossy audio always loses a little, so listen before approving: in the **Review conversions** tab, keys `1` and `2` switch between the original and the copy at the same moment. The signal-to-noise figure is only a rough measure of how much changed.

Only files above 1.25 times the target bitrate are converted, because encoding an already compact file again loses quality for little gain. Ogg Opus files are left as they are.

Apply to the finished build, after building: a later build may copy the original assets over it again. `apply` refuses the source `assets/` folder, and skips a file that is not the one that was converted.

## Images

`images` redoes only the compression of each PNG. The compressed data decompresses to the same bytes, so the pixels cannot change. Do not expect much: when this was written, only 27 of the base game's 755 PNG files got smaller, saving 0.2 MB.

## Performance

Start the game with `--perf-log`, or use `record`, which does it and reports when you close the game. Without the argument the recorder is not created. Logs are written to `perf-logs/` beside the game, one JSON object per line.

The recorder notes, once a second, the frame times and the memory; every slow frame, with what was loaded during it; and every few seconds the textures in the game's cache. It pauses while the window is not focused.

Loading is seen in two places:

- files the game's asset loader (`funkin.assets.Assets`) makes the game wait for are **timed**;
- images that arrive another way, such as through the `funkin.Assets` layer for mods, are seen when their texture is created, **without a time**.

Sounds loaded another way are not seen.

The first 3 seconds after a screen appears count as loading and are left out of stutter counts. Numbers describe the computer that recorded them: record on the weakest one you care about.

## Memory

The **Memory** tab shows what the game really held, which matters more than image sizes on disk: a PNG takes width x height x 4 bytes of video memory. The game already frees the copy in RAM of textures whose pixels it does not need to read, once they are on the graphics card.

The optimizer does not reduce memory use by itself yet.

## Tests

```
python -m unittest discover -s tools/optimizer/tests -v
```

The audio tests are skipped without FFmpeg. They check, among other things, that audio moved by 100 samples is detected as moved by 100 samples and rejected.
