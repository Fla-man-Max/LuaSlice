# Switching LuaSlice to the newest preview

LuaSlice most likely started from official commit `de2e8bc33` (FunkinCrew/Funkin, branch `preview/public-playtest`). It matches 488 of the LuaSlice .hx files exactly, more than any other commit.

The newest preview is `28495b1` (11 Dec 2026), 528 commits later.

A copy of the official preview with that history is in `Desktop/LuaSlice Preview Switch/funkin-preview-latest`.

Safe way to switch:
1. On the laptop (real git history), check the commit LuaSlice was forked from and confirm it is `de2e8bc33`.
2. Make the patch of official changes only: `git diff de2e8bc33 28495b1 -- source assets project.hxp hmm.json` in the official copy.
3. Apply it to a copy of LuaSlice with `git apply --3way --check` first, fix the files that conflict by hand, then build and test before replacing the real source.
4. The assets come from the `assets` submodule, so update that the same way.

Nothing in the LuaSlice source was changed for the switch yet.

## Dry run (11 Dec 2026)

The official code changes from `de2e8bc` to `28495b1` were tried on a throw-away copy of `source/` (the real source was not touched):

- 434 code files change in the official preview.
- 358 of them apply to LuaSlice cleanly.
- 71 have parts that clash with LuaSlice changes and must be merged by hand. The list is in `Desktop/LuaSlice Preview Switch/files-to-fix-by-hand.txt`. The biggest ones are PlayState, the Chart Editor files, Strumline, StrumlineNote, SustainTrail, Save, PolymodHandler, MusicBeatState and InitState.
- The full official patch is `Desktop/LuaSlice Preview Switch/official-changes.patch`.

Plan for the switch: apply the clean files on a copy, merge the 71 by hand one area at a time (play, chart editor, modding, save, ui), Haxe check after each area, then build and test before the copy replaces the real source. Assets (the submodule) need the same treatment.

## Merge (11 Dec 2026, evening)

Done in `Desktop/LuaSlice Preview Switch/` (the real source is still untouched):

- `merge/` is a git repo with three branches: `base` (official de2e8bc), `official` (28495b1), `luaslice` (this source). `luaslice` has the official changes merged in (commit "merged"). All 60 clashing files were settled by hand.
- Choices made: official Quick Panel, MenuList, PropertyAnimator, BaseRegistry and Chart Editor downscroll code were taken (they cover what LuaSlice had added). LuaSlice keeps: Stage and Animation editors (official removed them), Psych Lua hooks, online mode, modcharts, mod debug, options split (new official Low Latency, Renderer and phone Resolution options were added to Performance), chart editor hot reload snapshot, Editors page (now added to the new Quick Panel through PanelRegistry.listButtonData).
- `LuaSlice-new/` is a full copy of the project with the merged code, the official asset changes (307 files; funkin.json kept exactly as LuaSlice has it for the arrow glow) and libraries moved to the new versions.
- Next: lime must be rebuilt in `LuaSlice-new` (new lime needs its bgfx parts), then a Haxe check there, fix the compile errors, build and test. Only after the user tests it does `LuaSlice-new` replace the real source.

## Build (11 Dec 2026, night)

`LuaSlice-new` builds on Windows (release, 31 min first build): `LuaSlice Preview Switch/LuaSlice-new/export/release/windows/bin/LuaSlice.exe`. Not tested in game yet.

Things that had to be done in `LuaSlice-new` after the merge (all kept there; `merge/` only has part of them):
- New lime uses the bgfx renderer, so lime had to be rebuilt (`lime rebuild windows -release`, delete `.haxelib/lime/git/project/obj` first or harfbuzz fails to link). hmm install fails on hxcpp; libraries were set with `git checkout <ref>` instead, then `haxe compile.hxml` in hxcpp/tools/hxcpp.
- hxvlc is now haxelib 2.3.5 (installing it switched openfl/lime/hxcpp `.current` away from git; set back to `git`).
- The copy needs a `.git` folder, otherwise the GitCommit macro hangs the compiler.
- Stage and Animation editors put back (code, layouts, Save settings, DEBUG_STAGE key, CLI `--stage`, project.hxp flags).
- LuaSlice `refresh()` functions renamed (flixel now has its own refresh that sorts by zIndex): refreshView, refreshToolbox, refreshTimeline.
- Cutscene calls moved to `PlayState.cutscenePlayer` (playVideoCutscene, pauseCutscene, resumeCutscene, skipCutscene, onCutsceneEnded). `PlayState.currentConversation` is now a read-only helper.
- Modchart uses `strumline.noteDistance` and `velocityLanes` (Breno's code, smallest change).
- FixedBitmapData.hx removed (unused, mods get BitmapData through the alias).

## Local library fix (12 Dec 2026)

`.haxelib/flixel/git/flixel/graphics/tile/FlxGraphicsShader.hx` `__update()` sets renderScale only when it exists: `if (renderScale != null && renderScale.value != null) renderScale.value[0] = ...;` and always calls `super.__update()`. An early `return` there skipped the texture binding, so camera shaders (Philly Streets rain) drew the last used picture. On the bgfx renderer a shader that failed to compile has no uniform values, and without this line the game shows a Null Object Reference popup (Shader Editor, Asset Editor stage preview). Running Setup (hmm install) puts the original file back, so make this change again after a Setup.

`.haxelib/haxeui-flixel/git/haxe/ui/backend/ComponentGraphicsImpl.hx`: the pixel buffer is allocated as `w * h * 4` and filled with zeros, and only `min(pixels.length, w * h * 4)` bytes are copied. Without it the HaxeUI colour picker crashes with "End of file was encountered" (BitmapData.setPixels). Re-add after a Setup.
