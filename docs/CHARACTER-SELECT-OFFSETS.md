# Character Select offsets

The player and the girlfriend on the Character Select screen can be moved with the playable character's JSON file, without touching the animation software.

The file is `gameplay/playable-characters/<id>/<id>.json` (inside a mod, or in the game's assets). Add `characterData` with `offsets` under `charSelect`, and under `charSelect.gf` for the girlfriend:

```json
"charSelect": {
  "position": 4,
  "assetPath": "ui/character-select/characters/bf",
  "characterData": {
    "assetPath": "ui/character-select/characters/bf",
    "offsets": [12, -8]
  },
  "gf": {
    "assetPath": "ui/character-select/characters/gf",
    "characterData": {
      "assetPath": "ui/character-select/characters/gf",
      "offsets": [0, 20]
    }
  }
}
```

- `offsets` is `[x, y]` in pixels. A bigger X moves the character right, a bigger Y moves it down. Every animation of that character moves by the same amount.
- Always repeat the character's `assetPath` inside `characterData`, like the example. If it is missing, the game loads the character from the default folder.
- Leaving `offsets` out is the same as `[0, 0]`.

## Char Select Editor

Open it from the Debug Menu (CHAR SELECT EDITOR) or from the Quick Panel, Editors page.

1. Pick a playable character. The preview shows the Character Select screen (background, stage, curtains, lights and speakers) with the player and the girlfriend on it, so you can see where each one has to stand. The Show boxes hide the background or the speakers.
2. Change the numbers in the Offsets panel on the right (Player X and Y, Girlfriend X and Y). The characters in the preview move as you change them.
3. Use "Play" to try animations such as idle and select.
4. File > Save As writes the character's whole JSON file with the new offsets. Put it at `<mod>/gameplay/playable-characters/<id>/<id>.json`.

File > Reload From Game loads the saved offsets again.
