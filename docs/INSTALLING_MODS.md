# HTML5/Web (From Funkin' Crew)
1. Nope

# Windows
1. Start the game at least once. This will create a `mods` folder if it doesn't already exist, alongside the executable.
2. Extract the mod you downloaded from its ZIP file, and place the mod folder into the game's `mods` folder.
3. Restart the game. The game should detect the mod and start with it.

# Linux
1. Start the game at least once. This will create a `mods` folder if it doesn't already exist, alongside the executable.
2. Extract the mod you downloaded from its ZIP file, and place the mod folder into the game's `mods` folder.
3. Restart the game. The game should detect the mod and start with it.

# MacOS
1. Start the game at least once. This will create a `mods` folder if it doesn't already exist in the game's system files.
2. Right click `Funkin.app` and select `Show Package Contents`.
3. Navigate to `Contents/Resources/mods`.
4. Extract the mod you downloaded from its ZIP file, and place the mod folder into the game's `mods` folder.
5. Restart the game. The game should detect the mod and start with it.

# Android
1. Start the game at least once. This will create a `mods` folder deep in your system files.
2. Get an Android file browser that lets you view the app data files, or use Android Studio and open up the Device Explorer.
3. In internal storage, open `Android/data/me.luaslice/files/mods`.
4. Extract the mod you downloaded from its ZIP file, and place the mod folder into the game's `mods` folder.
5. Restart the game (you may have to [force close](https://support.google.com/android/answer/9079646?hl=en) the app first). The game should detect the mod and start with it.

# iOS
1. Start the game at least once. This will create a `mods` folder in your system files.
2. Open the Files app, and navigate to `On My iPhone` -> `Friday Night Funkin` -> `mods`.
3. Extract the mod you downloaded from its ZIP file, and place the mod folder into the game's `mods` folder.
4. Restart the game (you may have to [force close](https://support.apple.com/en-us/109359) the app first). The game should detect the mod and start with it.

# Old and Preview 4 asset folders

Native builds index supported old paths under their Preview 4 asset IDs. Mod priority is checked before folder layout: a higher-priority mod using an old path can replace a lower-priority mod using the new path. If one mod contains both copies, the Preview 4 path wins. The game does not move or copy the files.

Registry data keeps the existing compatibility rules for characters, stages, songs, note styles, playable characters, dialogue, levels, albums, freeplay styles and sticker packs. Known image, audio and UI aliases use the engine's existing path table. An unknown custom image path is not automatically matched by its filename.

For example, `images/characters/BOYFRIEND.png` can override `gameplay/characters/bf/bf.png`, and `data/characters/custom.json` is indexed as `gameplay/characters/custom/custom.json`. Old `_merge` and `_append` registry patches use the same canonical IDs and mod order.

Original Lua song scripts can live in `gameplay/songs/<song>/`, `data/songs/<song>/`, `songs/<song>/` or `scripts/songs/<song>/`. Matching filenames represent the same script; the current layout wins within a mod. `.lua` and `.luag` remain separate script types, and neither is loaded by the Psych `.luap` loader.

# Optional mod photosensitivity warning

Mod authors can opt in using the existing custom metadata object inside `_polymod_meta.json`. Keep the other required mod fields and merge this key into any existing `metadata` object:

```json
"metadata": {
  "photosensitivityWarning": "true"
}
```

The warning is shown before the selected mods' assets and scripts are activated. Players can continue or disable the existing Flashing Lights option and continue. Disabling this option only reduces effects that respect it; other mod visuals can still pose a photosensitivity risk. The option remains available in Options > Visuals.

Acknowledgment lasts for the current app session, including song restarts and unchanged hot reloads. Changing a flagged mod's metadata or disabling and re-enabling it requires acknowledgment again. Unflagged mods do not show this warning.
