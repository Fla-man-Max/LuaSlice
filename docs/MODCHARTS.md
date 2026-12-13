# Modcharts

A modchart animates the receptors and notes during a song. It only changes how they are **drawn**: hit timing, scoring, input and scripts work exactly as without it.

The modchart system is in development.

## Modchart Editor

In the main menu, press `Tab` to open the quick panel, then choose **Editors** > **Modchart Editor (WIP)** (desktop only). It plays the song's notes with the game's own strumlines, in a preview of the game's screen with some margin around it.

1. Pick a song, variation and difficulty, then **Load**. A modchart the game already has for the song is loaded with it.
2. Add events: double-click a row of the timeline (each row is a modifier), or set up the **New Event** panel and press **Add At Playhead**.
3. Select events to change them in the panel. With several selected, a change applies to all of them; changing the beat moves them together.
4. **Save** writes a JSON file where you choose. To use it in the game, put it in a mod as described below.

| Action | How |
| --- | --- |
| Play / pause | `Space` |
| One beat back or forward (four) | `Left` / `Right` (with `Shift`) |
| Back to the start | `Home` |
| Seek | Drag the ruler. Hold `Alt` to ignore the grid. |
| Scroll / zoom the timeline | Mouse wheel / `Ctrl` + wheel |
| Select | Click a block. `Shift`-click adds to the selection. Click a selected block again to reach one stacked under it. |
| Move / change duration | Drag a block / drag its right end |
| Add / delete with the mouse | Right-click an empty place / right-click a block |
| Add at the playhead | `Enter` |
| Delete | `Delete` |
| Undo / redo | `Ctrl+Z` / `Ctrl+Y` |
| Copy / paste at the playhead | `Ctrl+C` / `Ctrl+V` |
| Select all | `Ctrl+A` |
| Show the song without the modchart | `M` |
| Open / save / save as | `Ctrl+O` / `Ctrl+S` / `Ctrl+Shift+S` |

Keys are ignored while a text box has the focus; click the preview or the timeline to take it back.

Blocks are blue for both strumlines, green for the player and red for the opponent. Blocks that start on the same beat in a row are drawn on top of each other and labelled with how many there are.

Unsaved work is copied to `backups/modcharts/` beside the game every minute, when you discard changes and when you leave. **Open...** can read those copies.

When the file has separate events for a difficulty (see `difficulties` below), the editor edits those and keeps everything else in the file as it was. It cannot create such a section yet.

The preview does not show the stage, the characters or `ScrollSpeed` events. A hold that started before the point you seek to is not shown.

## Where the file goes

Beside the song's chart, in a mod or in the source `assets/` folder:

| File | Used for |
| --- | --- |
| `gameplay/songs/<song>/<song>-modchart.json` | The default variation |
| `gameplay/songs/<song>/<song>-modchart-<variation>.json` | A variation, such as `erect` |

Files in the source `assets/` folder are included by the next build. Copying a **new** file into the `assets` folder of a finished build does nothing, because the game only sees the files listed when it was built. Use a mod for that.

Edits to a file the game already knows about are picked up when the song restarts. Problems are written to the log with a `[MODCHART]` prefix. A bad entry is skipped, and a file that cannot be read is ignored, so the song always plays.

## Format

```json
{
  "version": "1.0.0",
  "events": [
    { "beat": 8, "duration": 2, "mod": "drunk", "value": 1, "ease": "quadInOut" },
    { "beat": 16, "mod": "x", "value": -80, "strumline": "player", "lane": 0 }
  ],
  "difficulties": {
    "hard": { "events": [] }
  }
}
```

`difficulties` is optional. A difficulty listed there uses its own `events` **instead of** the shared ones.

### Events

| Field | Required | Default | Meaning |
| --- | --- | --- | --- |
| `beat` | yes | | When the change starts. Negative beats happen during the countdown. |
| `mod` | yes | | The modifier to change. |
| `value` | yes | | The value it ends on. |
| `duration` | no | `0` | How many beats the change takes. `0` is instant. |
| `ease` | no | `linear` | A [`FlxEase`](https://api.haxeflixel.com/flixel/tweens/FlxEase.html) function, such as `sineIn`, `cubeOut` or `backInOut`. |
| `strumline` | no | `both` | `player`, `opponent` or `both`. |
| `lane` | no | all | `0` left, `1` down, `2` up, `3` right. |

A modifier keeps its value until another event changes it. An event that starts while an earlier one is still easing takes over from the value reached at that moment.

To jump to a value and ease away from it, put two events on the same beat, the instant one first:

```json
{ "beat": 46, "mod": "scale", "value": 0.4 },
{ "beat": 46, "duration": 1, "mod": "scale", "value": 0, "ease": "quadOut" }
```

## Modifiers

All of them rest at `0`.

| Name | Unit | Effect |
| --- | --- | --- |
| `x`, `y` | pixels | Moves right and down. These are screen directions, also in downscroll. |
| `z` | pixels | Depth. Positive comes closer, with perspective toward the middle of the screen. Keep it below about 800. |
| `angle` | degrees | Rotates each arrow clockwise around its own center. |
| `scale` | fraction | `0.5` is 150% size, `-0.5` is 50%. |
| `stealth` | 0 to 1 | `1` is invisible. |
| `reverse` | 0 to 1 | `1` moves the receptors to the other side of the screen and the notes come from the opposite direction. At `0.5` the receptors are in the middle and all notes overlap them. |
| `flip` | 0 to 1 | `1` mirrors the strumline. |
| `invert` | 0 to 1 | `1` swaps left with down, and up with right. |
| `drunk` | strength | Notes sway sideways in a wave. `1` is full strength. |
| `tipsy` | strength | Lanes bob up and down. |
| `beat` | strength | Notes kick sideways on every beat. |

Values outside the listed ranges are allowed and exaggerate the effect.

## Holds and depth

Hold trails bend: the same modifiers are applied along their whole length, including `reverse`. `scale` and `z` change their width, and `stealth` fades the whole trail by the value at its head. `angle` only turns arrows.

Within a strumline, receptors, notes and holds with a larger `z` are drawn over those with a smaller one. Holds stay behind notes, and one whole strumline is drawn over the other.

## Current limits

- Both edges of a bent hold stay level with each other, so a hold looks thinner where its path runs diagonally.
- Notes appear at the usual distance. Large `y` offsets, or `reverse` values near `0.5`, can make them pop into view.
- A missed note is removed when its position **without** the modchart leaves the screen.

## Trying the example

[`modchart-examples/bopeebo-modchart.json`](modchart-examples/bopeebo-modchart.json) goes through every modifier in the first 64 beats of Bopeebo. To play it, make this mod in the `mods` folder beside the game, then turn it on in the mod menu:

```
mods/modchart-example/
  _polymod_meta.json
  gameplay/songs/bopeebo/bopeebo-modchart.json
```

`_polymod_meta.json`:

```json
{
  "title": "Modchart example",
  "description": "Bopeebo with every modifier",
  "api_version": "0.8.0",
  "mod_version": "1.0.0"
}
```

## Code

| File | Contents |
| --- | --- |
| `source/luaslice/modchart/ModchartData.hx` | File format and validation |
| `source/luaslice/modchart/ModchartTimeline.hx` | Modifier values at any beat |
| `source/luaslice/modchart/ModchartModifiers.hx` | The math of each modifier, and perspective |
| `source/luaslice/modchart/ModchartHoldMesh.hx` | The mesh of a bent hold |
| `source/luaslice/modchart/ModchartDocument.hx` | A file being edited: undo, unsaved state and saving |
| `source/luaslice/modchart/ModchartTimelineView.hx` | Where things are in the editor's timeline |
| `source/luaslice/modchart/ModchartPlayfield.hx` | Applies the result while a strumline is drawn |
| `source/luaslice/modchart/ModchartLoader.hx` | Finds the file of a song |
| `source/funkin/ui/debug/modchart/` | The editor, with its layout in `assets/exclude/ui/editors/modchart-editor/` |

Apart from `ModchartPlayfield.hx` and `ModchartLoader.hx`, `source/luaslice/modchart/` does not depend on the game. Its tests run without building it:

```
haxe -cp source -cp tools/tests -main ModchartTest --interp
```
