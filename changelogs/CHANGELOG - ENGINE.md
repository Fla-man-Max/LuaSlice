# LuaSlice Engine Changelog
All notable changes will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## Preview #3

### Added

- Every editor has File > Preferences > Editor Colour. Each editor remembers its own colour.
- The HUD Editor can save into the base game as well as into a mod, and a saved HUD is used right away without restarting the game.
- The Quick Panel Editors page has the Asset Editor.
- The HUD Editor can now give upscroll and downscroll their own layout, pick which characters' icons to preview, shows the COMBO word, saves straight into an enabled mod (File > Save Into Mod) and uses colour wheels for the bar and score colours.
- Added a Hot Reload option (Options > Misc) to choose what F5 reloads, or to ask every time.
- Added Rim light to the Shader Editor effects, next to Color adjust.
- Colour settings in the Shader Editor have a colour wheel.
- Added a Hot Reload menu. Press Shift+F5, or use Hot Reload in the Debug menu or Reload Game on the phone Quick Panel, and pick what to reload: everything, everything without mods, or only songs and charts, characters, stages, or note styles and HUD files. F5 still reloads everything at once.
- Added a rim light shader to the Shader Editor's game shader list, with sliders for distance, strength, threshold, angle and colour.
- Added the HUD Editor (Debug menu and Quick Panel Editors page). Pick a note style, then drag the health bar, score, icons, rating and combo numbers in the preview, or type exact numbers. Nothing can be dragged off the screen. You can also change the bar colours and size, the score wording, size, colour and font, the rating and combo size and how long they stay, hide the icons, score, rating, combo or opponent arrows, and stop the icons bouncing. It saves a HUD file you can put in a mod, and it works with touch on phones.
- HUD files can now also move the health icons and change their size and bounce, hide the opponent arrows, change the score size, colour and visibility, and move, resize, hide and time the rating and combo numbers separately.
- Added the Health Bar Icon Colors option (Visuals, Notes group). The health bar takes its colours from the two health icons. HUD files can turn it on too.
- Philly Streets Erect has puddles with reflections too.
- Added Online 1v1. Press Online on the Quick Panel, type your name, then Create Room (you get a 6 letter code) or type a friend's code and Join Room. The room creator picks the song and difficulty, both press Ready and the song starts for both. Each player plays on their own, you see the other player's score live at the top, and both results and the winner show at the end. The game checks that both players have the same LuaSlice version, chart, song audio and song Lua scripts first, and tells you what is different. Botplay and practice mode are off, and the pause menu only has Resume and Quit Match. Your name and server are remembered.
- Online play works over the internet without hosting anything. The Server box says `public`, which uses a free public message server, so nobody has to open ports or install anything. You can still run your own server instead.
- Added a small free server for online play in `tools/online-server`. Run it with Node.js (`node server.js`), play on your home network, or share it over the internet for free with playit.gg. Its README explains every step.
- Lua scripts can use `isOnline` and the new hooks `onOnlineConnect`, `onOnlineDisconnect`, `onOpponentScore` and `onOnlineMatchEnd`.

### Changed

- LuaSlice is now built on the newest official Friday Night Funkin' preview (v0.9.0 Preview) and its new renderer. The Main Menu shows both versions.
- The Hot Reload menu pauses the song, music and controls while it is open, has a darker background and a new font, and shows "Reloading..." until the reload is done.
- Editor buttons, tabs, checkboxes, drop-downs, steppers and menus have rounded corners.
- The Online lobby has a new look with rounded rows.
- The Shader Editor's colour settings only use the colour wheel, and Whole screen puts the effect on the whole stage and characters.
- The HUD Editor no longer moves or resizes the health icons.
- The Quick Panel Editors page no longer lists the Stage and Animation editors.
- The Shader Editor's right panel is now in steps (scene, what gets the effect, settings, camera) with every drop-down labelled, plus Zoom In and Zoom Out buttons. Zooming goes towards the mouse, and on phones you can drag with one finger and pinch to zoom.
- Position boxes in the HUD, Char Select and Note Style editors use whole numbers.
- The Note Style Editor preview arrows can be tapped on phones.
- Puddle reflections on Philly Streets are clearer and cost less: they update 30 times a second and stop when no puddle is on screen.
- Discord now shows which editor or screen you are on (Stage, Shader, Dialogue, Note Style, HUD and other editors, Options, Credits, Results and more).
- The Note Colors page works on phones: tap an arrow, drag the colour bars, and tap HEX to type a colour code with the on-screen keyboard.
- Discord now shows "LuaSlice Engine" and one button, "Get LuaSlice Engine", that opens the LuaSlice page on GameBanana. Online matches show who you are playing against, and the online lobby and rooms have their own status.

### Fixed

- Fixed D, F, J and K only pressing the Note Style Editor preview arrows while the mouse was over the preview.
- Fixed a crash when health icons were removed while bouncing.
- Fixed the pixel arrows still looking lit up while you hold a key after hitting a note.
- Fixed Nene's Christmas, Dark and Tankmen versions and Pico's Christmas and Dark versions failing to load with a script error.

### Removed

- Removed Open Mod Menu, the Newgrounds login and, on phones, Open Debug Menu from Options.
- Removed the Test Debug Editor from the Debug menu and the Quick Panel.

## Preview #2

### Added

- Added the Note Style Editor. Open it with the NOTE STYLES button on the Note Colors page. Pick a note style, change the size and offsets of the arrows, the splash and the hold cover, watch the arrows react, and save. A style from a mod saves back into that mod, and a copy of a built in style goes into a mod folder called My Note Styles that you turn on in the Mod Menu.
- A note style can now name a different style for each side with `"playerStyle"` and `"opponentStyle"`. The player's arrows and notes use one, the opponent's use the other. You set them in the Note Style Editor.
- Added the COMBO word next to the combo numbers in the pop ups. A note style sets it with `"comboWord"`, like the digits.
- Added a Subtitles song event, with the text and how many seconds it stays. It shows when Subtitles are on in the Options.
- Added a search bar to Freeplay. Select the Random capsule, click or tap the bar and type to find any song you can play. Press Enter (Done on phones) to stop typing. Long searches scroll with the Left and Right keys.
- Options pages can have groups that open and close. Press Enter on a group with a `>` (or tap it on phones) to show its settings, and again to hide them.
- Added the lyrics for Spaghetti. A song can also have a `song-lyrics-clean.srt` next to `song-lyrics.srt`, which plays when Naughtyness is off.

### Changed

- The Options menu is now split into Gameplay, Visuals, Performance, Note Colors, Misc, Controls, Lag Adjustment and Save Data, in that order. Gameplay has Scroll, Ghost Tapping and Naughtyness. Visuals has Camera Zooms, Motion Blur, Flashing Lights, Subtitles and a Notes group (Strumline Background, Note Splashes, Hold Covers). Performance has Framerate and Debug Display groups. Misc has Haptics and Screenshots groups. Your saved settings carry over.
- Menus move more smoothly. The black screen between menus eases in and out with a slight blur, and Main Menu, Story Mode, Options and Credits zoom and fade in and out.
- Story Mode only shows the week you are on. Scrolling fades the old week out and the new one in, and the level name, score and track list slide in.
- The Freeplay stars and album art fade in when they change, and the Character Select name tag bounces when you switch characters.
- The Note Colors page now shows the real arrows with a colour picker (hue, saturation, brightness and a hex box) instead of a list of numbers.
- The arrows now play their whole glow when you hit a note, then stay in the pressed look while the key is held.
- The Chart Editor opens in the direction of your Downscroll option. The arrow row is centred on the red line, the Opponent, Player and Event buttons sit at the bottom edge in downscroll, and the long overview of the notes flips with the view.
- Note Splashes, Hold Covers and Strumline Background moved to Options > Visuals, and Naughtyness moved to Options > Gameplay.
- The right side of the Main Menu now says "LuaSlice Playtest Build (v1.1 Feature Preview #2)".

### Fixed

- Fixed the arrows lighting up a second time while a key was held after hitting a note.
- Fixed an arrow sometimes staying pressed after you let go of the key.

## Preview #1

### Added

- Added the Char Select Editor. It is in the Debug Menu and on the Quick Panel's Editors page. Pick a playable character, change the player and girlfriend offsets with numbers, and save them to the character's JSON. The offsets are explained in `docs/CHARACTER-SELECT-OFFSETS.md`.
- Added the Dialogue Editor to the Debug Menu. You can edit a conversation's lines, speakers, boxes, typing speed, sounds and backdrop. It checks your changes, saves, undoes and redoes, and the preview plays with the game's own dialogue.
- Added the Shader Editor. Pick one of 11 ready-made effects and watch it on a real stage with real characters, then change it with sliders and choose if it hits the whole screen or only some characters. Code editing is still there under Shader > Edit Code (Advanced). Export gives you a ZIP for mods, and tells you if it can't make one.
- Added the Modchart Editor (WIP) and the modchart system, from the shared repository. See `docs/MODCHARTS.md`.
- Added an Editors page to the Quick Panel.
- The Dialogue and Shader editors now use the Chart Editor's popups and click sounds.
- Added Psych Engine mod support. Drop a Psych mod into `mods/` and play it. See `CHANGELOG - PSYCH API.md`.
- Added a Memory Cleanup option in Options > Performance. When it is on, the game gives unused memory back after each screen change. It is on by default.
- Added HUD files for note styles. `funkin-hud.json` and `pixel-hud.json` sit next to the note style file and set the health bar (image, position, size, colours) and the score text (font, position, outline, wording). A note style with no HUD file uses the one from its fallback style. See `docs/HUD-JSON.md`.
- Added RGB notes. A note style can set `"rgb": { "enabled": true }` and use one green up arrow for notes, strums, hold notes, splashes and hold covers. The game turns it for each direction and paints it with the note colors. The Funkin and Pixel note styles use this now.
- Added a Note Colors page in Options, with red, green and blue numbers for the left, down, up and right notes, and a Reset Colors switch.
- Added `endOffsets` to hold covers in the note style. It moves only the end splash.
- Added Ghost Tapping as a setting. Off penalises every key press with no note near it, Smart only allows free presses in the gaps between sections, and On never penalises. It starts on Off on desktop and Smart on phones, like before.
- Note Splashes and Hold Covers can be turned off in Options > Gameplay.
- Added a Scroll setting in Options > Gameplay. Pick Upscroll, Downscroll or Middlescroll. It replaces the two old switches. Phones have no Middlescroll.
- The Main Menu has a new look. There is a black slanted shape on the left, the items are lined up on the left and slide in when the menu opens. The Options button is a gear on every platform: bottom right on PC, and next to the Back button on phones. On PC the gear lights up when you select or hover it. Press Right to get to it (or Down on Credits, Up on Story Mode) and press O to open Options.
- The right side of the Main Menu says "LuaSlice Playtest Build (v1.1 Feature Preview #1)".
- Added a lock icon next to locked weeks in the story menu. Story levels can set `unlockedAfter` to unlock after another week.
- Shaders can use `iBeat`, `uBeat`, `u_beat`, `iStep`, `uStep`, `u_step`, `iBPM`, `uBPM` and `u_bpm`. The game sets them from the song, like `time`. `u_time` and `iGlobalTime` are set too.
- Shaders made in the Shader Editor now follow the Target you picked when exported, in both the `.lua` and the `.luap` file.
- Countdown pictures can come from one sheet. Add `"frameName"` to the countdown `data` in a note style to pick a frame from the sheet's XML.

### Changed

- The Options menu is now split into Gameplay, Visuals, Note Colors, Controls, Lag Adjustment, Performance and Misc. Gameplay has Scroll, Ghost Tapping, Strumline Background, Note Splashes and Hold Covers. Visuals has Camera Zooms, Motion Blur, Flashing Lights and Subtitles. The old Preferences page is now Misc. Your saved settings carry over.
- The description box in Options goes the full width of the screen, grows to fit long descriptions and has an animated background.
- The Quick Panel's main page now has Exit Mod, Mods, Online and Editors. Freeplay and Options are not on it anymore.
- The Quick Panel's tab is hidden while Freeplay is open.
- Clicking an empty spot on the Chart Editor grid while notes are selected only deselects them now. Clicking beside the grid deselects too.
- The Dialogue, Shader and Char Select editors have their top menu in the middle, like the other editors.

### Fixed

- Fixed dialogue boxes, like the one in Roses, being drawn about half their width too far to the left.
- Fixed the phone vibration repeating after a hit. It stops right after the hit now.
- Fixed the strum flashing again when two keys are bound to the same direction.
- Fixed a step that fails at startup keeping the loading screen from finishing. The game carries on and logs the reason.
- Fixed the loading screen staying at 93% when a mod adds a scripted character, stage or other entry with the same name as one the game already has. Loading is counted by finished tasks now, not unique names. This also fixes the Characters list, which had its own copy of the same count.
- If parsing game data makes no progress for 10 seconds, the loading screen carries on and logs it.

## Preview 4

- Undoing a paste no longer inserts an extra selection action into the undo history.
- Closing a touch context menu releases its Back handler instead of leaving it attached to the editor.
- Note Properties reads older string-based checkbox values correctly, including `false`.
- Independent mods keep their own menu and state scripts instead of replacing each other by filename.

- Added Classic Grid alongside the Preview 4 grid. Switching styles keeps the chart position, lanes and snapping unchanged, and saves the choice automatically.
- Added a touch-friendly Shortcuts window with camera events, grid styles, selection tools and undo/redo. Extra choices stay inside the same window.
- Fixed moving notes with animation parameters duplicating them, and undoing a paste leaving deleted notes selected.
- Fixed chained drag and paste actions leaving duplicate notes after undo and redo.
- Note Properties now shows character targets and animation-lock controls correctly, including saved values and undo.
- Replacing chart audio releases the old tracks. Charts with a combined vocal file no longer become silent when character vocal IDs are present.
- Shortcuts keeps BPM edits tied to the current variation, and its note clipboard actions leave events alone.
- Character-specific Lua scripts no longer run as global scripts in other songs or menus. Removing an HScript also removes its callbacks without erasing a newer Lua replacement.
- Mod warnings now appear when enabling a flagged mod without restarting the game. Continuing loads the selected mods before returning to the requested screen.
- Fixed script file creation on Linux and blocked Windows directory junctions from taking script file access outside the game folder.
- Reload Game now keeps unsaved chart edits, the current difficulty and selections. Repeated reload requests are blocked until the first one finishes.
- Fixed embedded fonts being loaded as ordinary files, and Linux startup failing when the system has no preferred language.
- Open the Test Debug Editor from the Debug Menu to preview stages, playtest songs, and inspect objects, scripts, and events. Session overrides are temporary, and playtests don't count toward scores or progression.
- Song playtests have their own controls for botplay, HUD visibility, camera focus, and seeking. Free camera is available with botplay on.
- Android: `Options → Open Debug Menu` now leads to the editors. The Mods button is still on the main menu.
- The mobile Animation Editor has touch controls for zoom, character JSON import and export, and animation previews. Drag to pan, or turn on Finger Edit to adjust animation offsets in whole pixels. Shortcuts appear when a hardware keyboard is connected.

## v0.1.0 - 2026-10-29

- Psych Engine Lua API is finally fixed!

### Editor fixes

- Character previews now keep the character's original scale, including pixel characters, and update their position when resized. (FNF #8318)
- Fixed dragging the Offsets playhead or scrolling its preview on songs without player vocals. (FNF #8317)
- Fixed Offsets waveforms drawing outside their preview after scrolling. (FNF #8313)
- Aligned the Chart Editor playbar with the window and kept its handle reachable at both ends. (FNF #8314)
- Closing the Chart Editor restores the LuaSlice window title. (FNF #8311)

### Gameplay and input

- Fixed recycled notes keeping the previous note type's scoring settings.
- Fixed note-style offsets being lost when updating note hitboxes, and hold offsets not updating when changing styles.
- Fixed inputs outside the judgement window being counted as successful hits.
- Fixed song-end updates trying to use music that had already been stopped or cleared.
- Fixed Game Over music and the retry confirmation timer continuing while the window is unfocused with Pause on Unfocus enabled.
- Fixed precise input for controller triggers, duplicate controller listeners, and old bindings remaining after input is reinitialized.
- Fixed removing the last binding in Controls.
- Added optional note motion blur. It is off by default and leaves pixel notes unblurred.
- Fixed the song-shader setting not removing stage and camera effects. Max Low Quality also keeps song shaders disabled.

### Chart Editor and converters

- Fixed playtests returning straight to the editor when its opening fade finished late.
- Fixed playtest audio not starting correctly, including playtests started partway through a song.
- Reset Pause and Game Over state before starting another playtest.
- Fixed camera resets happening during a state switch instead of after the new state was ready.
- Fixed note parameters being shared between copied notes or lost when moving copied notes to another time.
- Fixed ghost notes, hold previews and event previews staying visible after they were no longer needed.
- Fixed audio previews, replaced instrumentals, vocals and waveforms not being released properly when importing another chart.
- Fixed missing character icons crashing the character selector and Metadata toolbox.
- Stopped audio changes from opening the Offsets or Freeplay toolbox just to refresh a value.
- Added Set Target Bop Speed to the character preview's supported events.
- Fixed Psych chart imports accepting the wrong `song` value as the chart, negative hold lengths, invalid scroll speeds and unsorted notes.
- Added conversion for Psych's older numbered note types, including Alt Animation, Hurt Note, GF Sing and No Animation.
- Fixed Codename charts wrapped inside a `song` object not importing correctly.
- Added Codename metadata and event-file lookup for charts stored in `charts/` and variation folders.
- Fixed Codename imports losing metadata fields, ignoring external BPM changes, or repeating BPM entries at the same time.
- Added support for Codename's numbered events and single-value event parameters, and corrected the School Evil stage name.
- Fixed invalid numeric chart values being accepted as BPM, timing or speed values.
- Added file-read error handling to the import dialogs. An unreadable audio file now reports the problem instead of crashing the picker callback.
- Fixed instrumental changes destroying the previous track before the replacement had finished loading.
- A missing or broken waveform no longer stops an otherwise valid vocal track from loading. Invalid audio is still rejected.

### Mods and the Mod Menu

- Fixed removed mods staying in the enabled-mod list and being reported as missing on the next launch.
- Kept mod order and deliberately disabled mods when rescanning. New valid mods are picked up automatically on mobile; desktop mods remain opt-in.
- Added a warning for folders missing `_polymod_meta.json`. Only that mod is skipped, and **Make one for me** creates a starter file without replacing an existing one.
- Mods become available when their missing metadata is added. Creating metadata does not convert the mod's charts or scripts.
- Set the supported mod API range to FNF 0.8.5 through 0.8.7.
- Fixed folder and ZIP mod audio loading through a web-request path on native builds. Audio is now read from the mod filesystem and decoded from its bytes.
- Added clearer errors for missing, empty or unreadable mod audio, and caught failures while queuing song audio.
- Fixed ordinary PNG mod images being treated as compressed base-game textures on mobile.
- Fixed Mod Menu entries being clipped out of their lists, and added a fallback for missing or broken mod icons.
- Restored the Mod Menu on mobile. Tap to move a mod between lists, swipe to scroll, or hold to drag it.
- Fixed touch scrolling being confused with dragging, taps activating buttons before release, and the Back action being missed with mixed touch/controller input.
- Fixed rescans interrupting Mod Menu transitions and missing folder changes when the number of installed mods stayed the same.
- Updated the Mod Menu instructions to match the controls on each platform.

### Scripting

- Switched native Lua from hxlua to LuaJIT through hxluajit and hxluajit-wrapper. Existing LuaSlice `.lua`/`.luag` scripts and Psych `.luap`/`.luapg` scripts keep their separate loading rules.
- Lua now uses Lua 5.1-compatible syntax. Lua 5.4-only syntax and bytecode need updating; `table.pack` and `table.unpack` remain available.
- Added the Psych 1.0.4 Lua bridge, mod-relative asset lookup, custom event/note-type scripts, song scripts, Haxe calls, custom substates and script reload support.
- Fixed song-script routing and kept unrelated songs' scripts from loading together.
- Fixed NxScript hooks not being retained, including scripts beginning with a UTF-8 BOM.
- Added bulk property setters/getters, property references, configuration helpers and shared tween helpers for LuaSlice Lua and SScript.
- Added Lua coroutine tasks with wait/cancel helpers, optional script profiling, runtime information and generated LuaLS definitions.
- Fixed property helpers retaining old objects after replacement. A failed bulk assignment reports its path without stopping the remaining assignments.
- Fixed SScript class scripts starting before their state was ready, and added class-script lifecycle hooks to substates.
- Connected LuaSlice's original Lua API to gameplay and menu events without repeating beat, step or focus callbacks.
- Added custom script events and `onCustom` hooks for HScript, LuaSlice Lua, Psych Lua, SScript and NxScript. Events support cancellation and stopping propagation.
- Fixed string-keyed Haxe Maps, including nested custom-event data, not reaching Lua as tables.
- Fixed stopped events continuing to later script targets, and inherited global Lua hooks running again for each local script.
- Added character overrides for asset paths, animations, scale and health icons across Sparrow, Packer, Animate Atlas, Multi-Sparrow and Multi-Animate characters.
- Added stage getters for BF, Dad and GF scroll factors and draw order.
- Fixed scripted note kinds and active song-event handlers not receiving `onCreate` after gameplay finished creating.
- Fixed scripts closing their Lua state while a callback was still running, and failed script initialization leaving a Lua state behind.
- Fixed reloads leaving custom note graphics and splash sprites behind.
- Added Psych Sparrow hold bodies and caps, including trimmed frames, downscroll and the older purple end-cap name.
- Reused matching generated hold textures and released them after reload or song cleanup without destroying textures still used by live or pooled notes.
- Updated `onSpawnNote` to pass strum time as its fifth argument, matching Psych 1.0.4.
- Script errors now include the mod, callback and traceback. Repeated identical errors are reported once per script instance.
- Updated both Lua API guides with script folders, examples, reload behavior and compatibility notes.

### Menus, editors and saves

- Fixed mobile Freeplay swipes not moving the song list, tracked the active finger through a drag, and kept flick scrolling separate from difficulty selection.
- Fixed Freeplay mouse-wheel/trackpad scrolling and stale highlighting after changing a song filter.
- Fixed option rows using the wrong camera or hitbox, which could toggle a different setting from the one being pressed.
- Moved Subtitles, Camera Zooms, Loading Screens, Flashing Lights and the mobile Pause Button to Performance.
- Added **Hit now!** on desktop and **Tap now!** on mobile above the calibration receptor when an input is due.
- Corrected the early/late direction and input timing used by lag calibration.
- Added trackpad panning to the Animation and Stage editors, with Ctrl+scroll for zooming.
- Fixed the Stage Editor keeping its file-drop listener after closing.
- Cleaned up Animation Editor character exports so unchanged default fields are left out, without changing the character being edited.
- Fixed save-version data sharing the default version object. Failed writes now report an error, and clearing a save stops if its recovery copy could not be written.
- Restored LuaSlice's Discord application ID when no custom ID is set.

### Builds and files

- Replaced the old setup batch file with `Setup LuaSlice.bat`, including Windows, Android, both, or setup-only choices.
- Windows and Android builds use a temporary short path to avoid long-path compiler and linker errors.
- Fixed Android release setup creating a broken signing configuration when keystore details were missing.
- Added Linux build instructions and a Linux x64 release build. The runtime checks also run on Linux.
- Added an iOS build workflow that produces an unsigned iPhone IPA and a simulator package. The IPA still needs Apple signing before installation on a phone.
- Fixed iOS simulator linking against the video library by using an ARM64 Mac runner and matching ARM64 tools.
- Removed the upstream Apple signing team from the local project. Signed builds can use `IOS_TEAM_ID` instead.
- Included the engine, FNF and Psych API changelogs and the LuaSlice API guide in the build's documentation assets.
- Stopped warning about missing optional Newgrounds environment values, while still checking values required by enabled features.

## [0.0.9] - 2026-09-08

- Updated to v0.0.9.

## [0.0.8] - 2026-08-23 | Funkin v0.8.6 Port

### Changed

- Ported LuaSlice to Funkin v0.8.6, and added and removed some stuff.

## [0.0.7] - 2026-07-29 | Story Mode and Chart Editor Bugfixes

### Added

- Added the Animation Editor. Made by the Nova Utils Team.
- Added the Level Editor. Made by the Nova Utils Team.
- Added a Automatic update system before the title intro when a newer LuaSlice version comes out.
- Added a Stage Editor conversion window for converting stage layout data between the Base Game, Psych Engine v1.0.4, and Codename Engine.
- Added support for Base Game `.fnfs` packages and JSON, Psych Engine JSON, and Codename Engine XML stage files in the converter.
- Added a Middle Scroll gameplay preference that centers the Player strumline and splits the Opponent notes along the sides.
- Added a one-click Windows setup and build batch file that installs everything you need to build the engine, before running `lime test windows`.

### Changed

- Improved Lag Adjustment with precise input timestamps, outlier-resistant averaging, and rounded final calibration values.
- Reworked gameplay input handling so keyboard, controller, and touch presses and releases are processed in their original timestamp order.
- Moved judgement ratings and combo numbers farther right when Middlescroll is enabled on desktop, or when Strumline Background is between 90% and 100% on all builds.
- Split the Opponent strumline background across its left and right lanes when Middlescroll is enabled.
- Replaced the unreleased trace only GitHub version check with an in-game release check that quietly continues when offline.
- Updated the main menu and Lua API version to `0.0.7`.

### Fixed

- Fixed Retry and F5 HUD-effect resets making Middlescroll Opponent receptors and notes fully opaque instead of restoring their 90% visibility.
- Fixed large mod textures causing gameplay audio to buffer-loop and song progression to stall when memory optimization ran immediately after playback began.
- Fixed duplicate bindings and keyboard, controller, and touch source-ID collisions causing lost, repeated, or mismatched inputs.
- Fixed fast inputs judging against the current frame instead of the input's actual song position, and made stacked note selection favor the closest valid note.
- Fixed input offset compensation being applied inconsistently to early inputs.
- Fixed normal and Chart Editor options reverting because a repeated save load could leave the active preferences attached to an outdated save object.
- Restored the original mobile HUD positions for the health bar, health icons, score, subtitles, ratings, and combo numbers.
- Restored the Freeplay rank glow, colored trail, and vignette after completing a song on Android.
- Fixed Shader events failing for animated fragment shaders, scripted HXC shader updates, `_amount` uniforms, case-sensitive shader names, and the Remove Existing Shaders option.
- Fixed rapid multi-touch Hitbox input leaving mobile strumline receptors falsely pressed or retriggering duplicate press animations.
- Fixed Chart Editor auto-save only counting from the first edit instead of restarting after each new change.
- Fixed Chart Editor metadata, BPM, time-signature, difficulty, audio-offset, and Freeplay-preview changes not consistently activating auto-save.
- Fixed a failed Chart Editor backup clearing the unsaved state instead of keeping the chart dirty and scheduling another auto-save attempt.
- Fixed a fatal crash in the Chart Editor when importing or loading `.mp3` files due to waveform generation failure.
- Fixed a fatal crash on Mobile devices when single or double-clicking notes and events in the Chart Editor.
- Fixed the Chart Editor Auto-Save preferences having overly restrictive minute bounds and failing to update the timer in some cases.
- Fixed Story Mode rejecting weeks that use only one or two custom difficulties instead of Easy, Normal, and Hard.
- Fixed Story Mode selecting an invalid remembered difficulty when changing to a week with a different difficulty list.
- Fixed the mobile Chart Editor requiring mouse hover to open Mirror Notes, Note Snapping, and Live Input Mode.
- Fixed Live Input Mode touch selections not reliably updating the active input style.
- Fixed F5 bypassing the Chart Editor reload path and failing to hot-reload a PlayState opened as a Chart Editor playtest substate.
- Fixed F5 only rescanning Lua scripts during normal gameplay instead of reloading the current song and its assets.
- Fixed note splashes being shifted left by an extra half-sprite offset.
- Fixed the Chart Editor character selector crashing when a character has a missing or invalid animated Freeplay icon.
- Fixed the Chart Editor character selector opening below the health icons and becoming hidden while using Downscroll.
- Fixed the Stage Editor converter accepting files that do not match the selected source engine.
- Fixed the Stage Editor Test Stage button being blocked by its own UI focus.
- Fixed the mobile Hitbox layout removing the press and release events required to hit notes.
- Repositioned and resized the mobile Hitbox layout into a safe lower-screen touch pad, with the receptor line kept above it instead of overlapping the notes.
- Fixed mobile Hitbox touches lighting up without reaching the gameplay note input queue.
- Kept Freeplay difficulty names and dots visible in Minimal and Max low-quality modes while hiding the difficulty selector arrows.
- Fixed the split Opponent receptors and incoming notes staying at the top of the screen when using Downscroll with Middlescroll.
- Fixed the split Opponent strumline backgrounds not lining up with their receptor pairs.
- Fixed Chart Editor Instrumental, Player Vocals, Opponent Vocals, and playback-speed preferences sometimes being overwritten by temporary minimum UI values.
- Restored the glowing selected song text in Freeplay on Android. HAPPY LEN?? HUH???
- Replaced the broken mobile Hitbox layout with four full-screen touch lanes that keep the normal strumline and Up/Downscroll layout.
- Fixed mobile Arrow and Hitbox controls changing the gameplay strumline layout, and force Arrow controls while an external keyboard or controller is connected. ops
- Fixed Chart Editor audio, playback, note snapping, input mode, Downscroll, theme, hitsound, and subtitle preferences not saving immediately on mobile.
- Fixed the Difficulty toolbox Load Metadata, Load Chart, Save Metadata, and Save Chart buttons doing nothing on mobile.
- Added 0% to the mobile Hitbox Transparency range so its resting lanes can be completely invisible.
- Fixed the mobile Chart Editor Metadata toolbox crashing when opened before an instrumental was loaded.

## [0.0.6.5] - 2026-07-23 | Small Bugfix Update

### Added

- Added `.mp3` support when loading Chart Editor instrumentals and vocals, including the Psych Engine import flow.
- Added a Chart Editor Preferences submenu with an auto-save interval from 6 to 29 minutes.
- Added an enabled-by-default mobile preference for double-tap deletion of notes and events.

### Changed

- Updated the main menu and Lua API version to `0.0.6.5`.

### Fixed

- Fixed Chart Editor preferences such as theme, metronome, hitsound, audio, playback, Downscroll, and note settings not always being flushed when leaving or reloading the editor.
- Fixed Downscroll waveforms rendering in the wrong direction and bouncing with animated Player/Opponent icons.
- Fixed a Title Screen input bug reported by `that0neidiotgb` and `characterfilemissing` where rapid clicks could skip past the logo and GF screen.
- Fixed vocal lookup used by the Chart Editor and song loading failing to find valid unsuffixed Player, Opponent, and legacy vocal files when a variation-specific file was unavailable.
- Fixed Chart Editor Downscroll waveform and Player/Opponent icon alignment, keeping the icons above the playbar and each waveform connected to its matching icon.
- Fixed deleted Chart Editor events leaving stale sprite and tooltip references that could crash the game.
- Fixed the Chart Editor Preferences submenu requiring mouse hover on mobile; tapping it now opens the submenu.

## [0.0.6] - 2026-07-22 | planned from 2026-06-18 :sob:

### Added

- Added `Preload Resource` for images, sounds, music, characters, stages, stage objects, shaders, and dialogue data.
- Added `Play Audio` with actions for playing, resuming, changing volume, pausing, and stopping tagged audio.
- Added `Shader` support for applying and removing `.hxc` and `.frag` shaders, including multiple properties in one event.
- Added reusable Overlay and Blackout events with colors, gradients, images, animated atlases, cameras, blend modes, opacity, and fading.
- Added `Play Dialogue`, HUD Fade, Camera Flash, Camera Shake, and Stage Object Control as normal Chart Editor events.
- Added `Play Countdown`, which shows and plays the normal countdown without restarting or resyncing the song.
- Added `Return to Original Speed` to the Scroll Speed event.
- Added an approximate Overlay and Blackout preview to the Chart Editor event toolbox.
- Added a layered HUD Fade preview for the strumline, notes, health bar, and icons.
- Added dedicated Chart Editor icons for Play Audio, Shader, Blackout, Stage Object Control, and HUD Fade.
- Added `Create Solid Block` below Find Object in the Stage Editor. The block can be edited through Object Properties.
- Added native mobile Chart Editor support, accessible from `Options > Chart Editor`.
- Added number, whole-number, on/off, X/Y, and color controls for Shader event properties.
- Added `Health Drain` with persistent per-second Player/Opponent draining, amount `0` to stop, optional score changes, and a `Die?` toggle (visible when Player is selected) so health can drain without killing the player when disabled.
- Added target compatibility filtering for `Shader` events. Shaders can declare supported target types, camera targets, and character targets (or restrictions like `//@no-hud`), automatically hiding unsupported choices in the Chart Editor dropdowns.
- Added a mobile-only hot-reload button in the top-right corner of the Main Menu with a cyan tint and 60% resting opacity to trigger a state reload (F5).
- Added softcoded Lua state and substate opening for scripted and built-in state classes.
- Added object shader targets to the Haxe and Lua APIs, including `DropShadowShader` support for named stage objects.
- Added a Difficulty toolbox action for deleting a non-default variation and every difficulty inside it.
- Added a secret when there's an error with a script.
- Added Lua helpers for reading GC memory usage and temporarily hiding or restoring the built-in debug display.

### Changed

- Removed the `Pause Gameplay` option from `Play Dialogue` event settings.
- Reworked gameplay memory cleanup to release finished song audio and CPU-side copies of large textures without destroying live Flixel graphics.
- Updated the main menu and Lua API version to `0.0.6`.
- `Play Dialogue` now lists real conversation JSON entries, preloads its music and visuals, and releases them after the dialogue closes.
- `Shader` now lists both `.hxc` classes and `.frag` files, reads their uniforms, provides BF, Dad, and GF targets, and can ignore fully transparent sprite pixels.
- File-based events now use explicit paths, starting at `assets/` by default.
- F5 and song retries now clear event-created audio, shaders, overlays, dialogue, tweens, and timers before restoring the song.
- Centered the Chart Editor menu buttons.
- Renamed the HUD Fade `Receptors` label to `Strumline`.
- Changed HUD Fade duration to use beats so chart timing is easier to control.
- Replaced hex color text fields in the new Chart Editor events with color-wheel pickers.
- Changed event blend modes from text fields to a list of supported modes.
- Moved the layered HUD Fade preview assets into the shared Chart Editor HUD folder.
- Score text now fades with the health bar instead of using a separate HUD Fade target.
- Split Play Audio into an audio folder path and audio filename while keeping tagged controls.
- Reordered Chart Editor events so the most commonly used camera, speed, resource, shader, character, and stage events appear first.
- Shift-clicking a placed event now selects it and opens its Event Data toolbox, including events missing from a stale dropdown.
- Shader property controls now use one clean slider with an integer value display. Values move by 1 normally and by 5 while Shift is held.
- Debug builds now identify both LuaSlice and FNF before the branch, commit, modified state, and prototype label.
- Overlay image events now preload their PNG and animated XML/TXT atlas data before gameplay.
- Reworked Psych Engine imports into a step-by-step flow for up to eight difficulty charts, optional events, and required instrumental, Player Vocals, and Opponent Vocals files. Android uses its native document picker for every step.
- Startup now keeps only commonly reused textures and sounds permanently cached instead of loading nearly every UI texture into memory.
- Reworked state caching so song assets survive loading while unused assets are retired before Flixel's state cleanup and released as soon as the old state is destroyed.
- Low Quality Minimal now avoids loading hidden Freeplay capsule details and disables off-screen stage sprites at a low update rate.
- Low Quality Max now skips heavy album, difficulty-star, flame, score-number, note-splash, hold-cover, and combo-number assets instead of loading and hiding them.
- Optimized Philly Streets and Philly Streets Erect by skipping disabled rain-shader updates, sharing mist calculations, sorting added mist layers once, and reducing Erect mist layers under Low Quality.
- On mobile, the Chart Editor now opens only from its Options entry.
- Low Quality Minimal and Max now skip video and dialogue cutscenes, while None keeps the normal cutscene flow.
- Reorganized the Lua implementation into focused files under `source/lua` so its APIs, menus, options, shaders, logging, and script discovery are easier to maintain.
- Replaced the mobile Upgrade menu item with the Merch item.
- Updated the LuaSlice logo and the platform build icons.
- Added a Discord item after Options on the Main Menu using the supplied Discord atlas and invite link.
- Locked `Remove Existing Shaders` on for this release because I can't get it to work, I'm sorry! 

### Fixed

- Fixed the Discord Main Menu item leaving menu navigation disabled after opening the invite link.
- Fixed F5 rebuilding the hidden PlayState while Game Over owned the player character, which shifted the death sprite and left a duplicate idle frame behind it.
- Fixed the volume-key plugin crashing during reload frames where player controls were temporarily unavailable.
- Fixed F5 triggering both the global asset reload and Lua hot reload in PlayState, which destroyed the song audio and caused a null-reference crash in the same frame.
- Fixed Shader event slider persistence and real-time number display updates so values remain correct across editor sessions.
- Fixed Shader slider dragging rebuilding note displays and HaxeUI layouts unnecessarily.
- Added null safety across `SoundGroup` operations to prevent crashes while switching states or cleaning up PlayState audio.
- Fixed shared Animate Atlas textures being destroyed while another live character or stage still referenced them, preventing compatible mod characters from crashing during rendering.
- Reworked the Psych Engine 1.0.4 importer around its real `psych_v1` format, including player/opponent lanes, GF camera sections, BPM sections, animation targets, note types, embedded events, and companion `events.json` files.
- Fixed Psych charts with an empty stage field by applying Psych Engine's normal song-to-stage fallback.
- Added a clear import error when `events.json` is selected instead of a Psych song chart.
- Fixed selecting HUD Fade crashing when stale event fields were still stored by the Chart Editor toolbox.
- Fixed HUD Fade opacity removing its preview image. Each HUD target now previews independently while the background remains visible.
- Fixed HUD Fade Sine and Quad easing previews not updating after Linear.
- Fixed F5 or asset reload crashing while a Play Dialogue conversation was active.
- Fixed Play Dialogue not opening during Chart Editor playtests.
- Fixed Play Dialogue, conversation music, and tagged audio volume fades crashing because `FlxSound.volume` could not be reflected by `FlxTween`.
- Fixed Overlay preview opacity hiding the preview and color-picker changes not refreshing it correctly.
- Fixed Overlay color-wheel values not reaching the in-game solid and gradient colors.
- Fixed HUD Fade target opacity changes not refreshing the layered preview.
- Fixed Blackout leaving uncovered screen space when used on a zoomed camera and removed its unnecessary Chart Editor preview.
- Fixed Chart Editor color pickers updating the preview without saving the new color into the event data.
- Fixed Play Dialogue portraits, dialogue boxes, and typing sounds failing when a Week 6 conversation runs in another song.
- Fixed Play Dialogue music not resolving from the Week 6 asset library.
- Fixed gradient overlays rendering as a few large bands instead of a smooth gradient.
- Fixed shader cleanup skipping some characters, sprites, or cameras after restarting a song or reloading with F5.
- Fixed normal Android release builds enabling advertisements when `.env` only contained signing information.
- Fixed existing Chart Editor event icons not refreshing after their event type changed.
- Prevented missing event resources, Lua files, audio tags, shaders, targets, dialogue, stage objects, and animations from crashing gameplay.
- Prevented repeated tagged audio, shader, overlay, tween, and timer resources from leaking after retries or leaving PlayState.
- Fixed Blackout's `Keep HUD Visible` option so the blackout renders on the game camera.
- Fixed shader fade-out starting from the wrong value when no fade-in ran first.
- Fixed Stage Editor local image loading by decoding the selected image directly instead of copying an incomplete preview frame.
- Added Stage Editor support for loading and preserving Animate Atlas spritemaps and their atlas settings.
- Fixed missing stage images hard-crashing the Stage Editor; affected objects now use a visible placeholder and report the missing path.
- Fixed Psych Engine imports so the song chart is selected first and the optional `events.json` file is selected second. Difficulty-suffixed and unsuffixed chart names are supported.
- Fixed Android Chart Editor chart, instrumental, vocals, metadata, and import boxes not opening the document picker. Imported, opened, and new `.fnfc` charts now save under the top-level `Charts` folder beside `mods`.
- Fixed mobile Chart Editor theme selection not applying reliably by placing Light and Dark directly in the touch-accessible View menu.
- Fixed HUD Fade Player/Opponent targeting for icons, strumlines, note heads, sustain trails, hold covers, and incoming notes.
- Fixed HUD Fade side previews reusing a stale cached frame after changing target or opacity.
- Fixed overlapping Both, Player, and Opponent HUD fades fighting over the same stored target.
- Fixed Shift-clicking a placed event crashing when its event type was not already present in the Event Data dropdown.
- Fixed Shader event tooltips listing controls that do not apply to the selected target or property type.
- Fixed disabling `Ignore Transparent Pixels` still preserving fully transparent pixels instead of processing the complete sprite texture.
- Fixed HUD Fade values remaining on note heads, sustains, hold covers, strumlines, icons, or the health bar after retrying or pressing F5.
- Fixed Health Drain applying only one health change instead of remaining active until another Health Drain event changes or stops it.
- Fixed helper-based fragment shaders such as `rain.frag` failing to compile through the normal runtime shader path.
- Fixed simultaneous Shader properties cancelling each other's tweens when they shared one shader tag.
- Fixed song-cache cleanup trying to unload a missing `songs` asset library.
- Fixed Low Quality changing the saved Shaders option instead of temporarily overriding it during gameplay.
- Fixed Low Quality Max disabling the hidden Freeplay difficulty controls and preventing difficulty changes.
- Fixed stage changes retaining references to culled sprites from the destroyed stage.
- Restored the original A-Bot visualizer after automatic audio-source switching stopped VIZ bars from working.
- Restored the original cached instrumental and vocal loading path so completed songs reliably leave gameplay again.
- Reverted the recent Character Select icon tint changes to the original behavior.
- Stabilized Character Select analyzer reconnects and limited its updates to 30 Hz without changing its visible behavior.
- Fixed failed or interrupted week cutscenes leaving video, dialogue, conductor, music, or black-screen objects alive.
- Fixed cache retirement destroying source atlases still used by combined Chart Editor note and event-icon frame collections.
- Fixed repeated Freeplay, Story Mode, and Options visits retaining a Freeplay rank camera, faded Story backgrounds, and the previous Options state.
- Fixed Philly Streets rain filters replacing unrelated camera filters, remaining registered after the stage closed, or returning when song shaders were disabled.
- Fixed Shader events leaving native character, object, stage, and camera shaders active. Removed shaders are restored safely after retry, reset, or F5.
- Fixed LuaSlice camera shaders replacing unrelated existing camera filters instead of preserving and restoring them.
- Fixed variation headers not becoming active before `Remove Variation`, which incorrectly tried to remove the Default variation.
- Fixed delayed memory cleanup destroying Freeplay album artwork that was still in use.

## [0.0.5] - 2026-07-12

### Added

- Added a `Psych Engine (V1.0.4)` Chart Editor importer for notes, sustains, BPM changes, characters, stages, note types, embedded events, and companion `events.json` files.
- Added a macOS GitHub Actions workflow that builds both the iOS Simulator app and an unsigned ARM64 IPA for physical iPhones. The Windows batch file starts the build and downloads both artifacts automatically.
- Added a working Downscroll view to the Chart Editor, including notes, hold notes, events, grid navigation, playhead controls, measure markers, and the note preview.
- Added `Change Stage`, which replaces the active stage and loads its JSON, scripts, shaders, character positions, and camera data.
- Added `Change Character`, which replaces the Player, Opponent, or Girlfriend and loads matching `.lua`, `.luag`, `.hx`, and `.hxc` character scripts when the event runs.
- Added Chart Editor icons for `Change Stage` and `Change Character` events.
- Added optimized Lua helpers for namespaced sprite, camera, debug, property, save, shader, script, timer, song, and event usage.
- Added batch property updates and cached property refs so scripts can avoid repeated string-path work in `onUpdate`.
- Added lazy event helpers like `song.atBeat`, `song.atStep`, `event.on`, and `event.once` so scripts can use event-based logic instead of polling every frame.
- Added a Performance tab in Options.
- Added a song shader toggle for stage and character shaders.
- Added Low Quality modes: `None`, `Minimal`, and `Max`.
- Added a live Lua API registry with `LuaSlice.api.list`, `LuaSlice.api.find`, `LuaSlice.api.docs`, and `LuaSlice.api.writeDocs`.
- Added Lua group/layer helpers so scripts can organize sprites and apply shared alpha, layer, property, and tween changes.
- Added `LuaSlice Lua API.md` as a full Lua API reference beside the engine changelog.
- Added safer namespaced helpers for window titles, characters, stages, options, tween pause/resume, camera tweens, beat ranges, script information/control, shader checks, and table-configured option pages.

### Changed

- Updated the main menu and Lua API version to `0.0.5`.
- Moved FPS, Unlocked/Unlimited FPS, VSync, Debug Display, and Debug Display BG from Preferences into the Performance page.
- Removed unused and unnecessary development assets and images to reduce the release size.
- Successful builds now create a timestamped summary and print `Build Log located at: PATH` when they finish.
- Optimized Chart Editor redraws by reusing render lists, avoiding unchanged HaxeUI updates, and skipping repeated event-icon and sorting work. (Paused around 800~ FPS, while song playing around 630~700.)
- Updated the optional pause Options example to return to the song through `howExit` without hiding the Options `EXIT` item.
- Optimized Lua hook dispatch so isolated `.lua` hooks are cached when scripts load, and unused hooks are skipped instead of being searched every call.
- Updated `mod-example.zip` with examples for save, debug, property refs, event helpers, timers, and namespaced shader usage.
- Low Quality `Minimal` now trims heavier Freeplay UI, disables song shaders, hides HUD icons, and culls fully off-camera stage sprites during gameplay.
- Low Quality `Max` now hides the health bar, combo numbers, hold covers, extra Freeplay decorations, and the rare alternate pause route.
- Updated `mod-example.zip` with clearer optimized API and Performance Options examples.
- Low Quality `Max` now keeps the DJ background/backcard visible like `Minimal`.
- Low Quality `Max` now keeps rating popups such as `Sick` and `Good`, while still hiding combo numbers.
- Updated `mod-example.zip` with a group/layer/API docs example.
- Updated `mod-example.zip` with an example covering the latest safe API helpers.

### Fixed (From V0.0.5 and Before)

- Fixed Android Unlimited FPS appearing inconsistently and only changing LuaSlice's software cap without requesting the display's highest supported refresh mode.
- Replaced the mobile Save Data Options `EXIT` list item with the normal touch back button.
- Fixed Nene's A-Bot visualizer being hidden by Low Quality off-screen culling and made Char Select reconnect its music analyzer reliably.
- Reworked Player and Opponent Preview bounds for regular, pixel, spritesheet, and atlas characters. Idle and active animations are measured once, cached, and added to a stable envelope that preserves animation offsets without rescanning every frame.
- Fixed `Change Stage` support for Erect stages by fully unloading the old stage, creating a fresh scripted stage, clearing stale shaders, and rerunning the new stage's `.hxc` setup and character positioning.
- Fixed broken stage or character scripts repeatedly opening error windows. Invalid scripts are skipped and scripted characters/stages fall back to their data implementation when possible.
- Fixed failed global `.luag` files leaving partially registered hooks active.
- Fixed stage and character changes not resetting correctly after restarting or reloading Lua with F5.
- Fixed Nene's A-Bot support objects and visualizer not attaching or initializing when `Change Character` replaces Girlfriend mid-song.
- Fixed pausing after repeated character changes crashing when pause music could not allocate or load.
- Fixed Chart Editor Playtest's `Enable Song Scripts` only controlling `.hxc`; it now also controls song-scoped `.luag` scripts without adding `.lua` to the toggle.
- Fixed saved Chart Editor Downscroll reopening with an upscroll waveform and note overview.
- Fixed shader cleanup failing Windows compilation because of Haxe null-safety checks.
- Fixed oversized and unreliable mobile Main Menu touch boxes by matching touches against the rendered menu artwork on Android and iOS.
- Fixed Android Preferences touch checks after scrolling and stabilized Unlimited FPS visibility by caching the device's maximum supported refresh rate.
- Fixed Downscroll cursor placement snapping one note-snap level too early.
- Fixed multi-note mouse dragging reusing the previous drag offset.
- Fixed Lua shader application still being allowed in PlayState when song shaders are disabled by Performance settings.
- Fixed Freeplay becoming stuck after Low Quality hid objects before the Freeplay intro finished setting up input.
- Fixed the Performance tab becoming hard to navigate when Low Quality disabled the Shaders row.
- Fixed Low Quality `Max` still allowing note splashes.
- Fixed Low Quality `Max` Freeplay album art, album titles, stars, highscore digits, and clear percent being able to reappear after later Freeplay updates.
- Fixed Low Quality `Max` Character Select still showing the crowd and nametag while keeping the character/GF visualizer visible.

## [0.0.4] - 2026-06-27

### Added

- Added `configureLuaPauseMenu({...})` so Lua can edit built-in pause items, hide items, add custom entries, and change item positions.
- Added `setLuaPauseMenuItem(matchOrId, label, position, target, hidden)` for simple base/custom pause menu edits.
- Added pause menu targets for `resume`, `restartSong`, `changeDifficulty`, `practiceMode`, `exitToMenu`, `options`, `callback`, and custom `.hx/.hxc` state classes.
- Added pause-opened Options support so Lua can hide the Options `EXIT` item and control where exiting Options goes.
- Added a configurable Lua pause menu shortcut example.
- Added `initLuaShader(name)` for loading a shader by name.
- Added `setShaderOnSprite(sprite, tag)` for simple sprite shader assignment.
- Added `getLuaSave(key, fallback)` and `setLuaSave(key, value)` for persistent Lua data.
- Added Freeplay, Story Menu, and Results Lua hooks.
- Added `-DFEATURE_LOGGER` for cleaner live Lua script/error/variable logging during dev builds.
- Added `-DNO_LUA` as a simple way to build LuaSlice without Lua support.
- Added `setLuaPauseOptions(howExit)` so pause-opened Options return behavior is set through a clear API instead of item config fields.
- Added pause item config so targets like Options can have pause-only behavior without changing the normal menus.
- Added timestamped build logs under `BuildLogs/<target>/` so new logs do not overwrite older ones.
- Added one naming pattern for build logs: `BuildLogs/<target>/log-<target>build-YYYY-MM-DD-HH-MM-SS[-label].txt`.
- Added a Save Data Options page for clearing all data, song data, options, or controls separately.
- Added an Android Unlimited FPS option for displays that report support above 60 Hz.

### Changed

- Updated the main menu version text to `V-slice: v0.8.5 | LuaSlice: v0.0.4`.
- Reworked Lua shader helpers so simple scripts can use `initLuaShader`, `makeLuaShader`, `setLuaShader`, or `setShaderOnSprite`.
- Reworked Lua error popups so useful suggestions show in the popup, not only in the report file.
- Made the Lua API default for normal native builds, so `lime build windows` and `lime test windows` include it without extra defines.
- Changed `-DFEATURE_LOGGER` builds to output under `export/logger`.
- Updated the pause menu example so custom item ids can target actions like `practiceMode`, `restartSong`, or `options`.
- Updated the example Modifiers options page with health drain and watermark controls.
- Replaced the old pause add/hide example with a config-based `.luag` example.
- Reworked pause menu config so scripts can define it once and LuaSlice applies it whenever the pause menu opens.
- Added an isolated `.lua` pause shortcut example beside the `.luag` copy so global hook conflicts cannot hide the Options entry.
- Added the missing example script folders to `mod-example`.
- Added simple menu and shader example scripts to `mod-example`.
- Updated the health drain example so it stops draining while the player is singing.
- Updated example scripts to use the simpler pause/menu/shader helper functions.
- Replaced the old Options-only pause example with a target-based pause menu example.
- Organized engine changelogs into `changelogs/`.
- Organized build logs into `BuildLogs/<target>/`.
- Organized extra/source packaging files into `other/`.
- Organized icon and art files under `art/` and `art/icons/`.
- Organized setup docs under `docs/setup/`.
- Kept the example mod package at `example_mods/mod-example.zip` and removed the old RAR package.
- Restored Android as a playtest target after fixing the startup and orientation problems.
- Made the Android forced-landscape patch run from the project postbuild step, so it survives clean Android exports.

### Fixed

- Fixed returning from Main Menu targets resetting selection back to Story Mode.
- Changed Android package/save branding from Funkin defaults to LuaSlice branding, using Fla-man-OFFICIAL for save path and LuaSlice for company/app metadata.
- Fixed Lua table conversion so reading mixed/sparse tables does not corrupt Lua iteration or drop numeric entries.
- Fixed Lua-created objects not being destroyed outside PlayState during reload/cleanup.
- Fixed F5 hot reload being able to run twice in the same frame.
- Fixed duplicate Lua main menu items leaving old sprites behind.
- Fixed Lua option pages being able to collide with built-in Options pages.
- Fixed Lua shader camera filters stacking when reapplied.
- Fixed Lua note payload fields turning null values into the string "null".
- Hardened Lua number argument reads so non-number values fall back safely.
- Fixed Lua pause menu config positions so very low values clamp to the top and very high values clamp to the bottom.
- Cleaned up PlayState Lua folder reload rules so F5 keeps `scripts/lua`, `scripts/luag`, menu, and options behavior consistent.
- Fixed pause menu config only working during the pause hook instead of from normal script setup.
- Hardened the pause shortcut example so it reapplies config from `onCreate`, `onReload`, and `onPauseMenuCreate`.
- Fixed pause-opened Options leaving keyboard input disabled, which broke retry and back controls after returning or dying.
- Updated Lua error-window suggestions for v0.0.3-v0.0.4 APIs, including pause menu, options, menus, shaders, reload, and event APIs.
- Fixed Lua error suggestions being hidden from the popup even when the report had one.
- Fixed missing direct API bindings for the simple shader helper names.
- Improved Lua error popups so FPS/memory warnings only show for hooks that can spam errors, while reports still use `None` when no useful suggestion exists.
- Moved Android build/runtime logs into `BuildLogs/android` and kept the clean log split into `# Info` and `# Error/s`.
- Updated project paths for organized `other`, `changelogs`, and `art/icons` folders.
- Fixed hold-cover cleanup/reuse so recycled sustain notes do not keep stale cover links or crash when a cover ends without a valid hold note.
- Fixed pause-opened Options hiding `EXIT` leaking into normal Main Menu Options.
- Removed noisy per-frame perf spam from the Lua logger.
- Simplified the pause Options example so it only adds the Lua Options shortcut instead of replacing the whole pause menu.
- Updated the pause Options example to configure the pause-opened Options screen directly with `hideExit` and `howExit`.
- Verified the Windows Lua-enabled build still compiles after the latest fixes.
- Verified the Windows build after removing the Android export folders.
- Fixed Android startup crashes caused by early mobile rendering and asset loading paths.
- Fixed Android main menu rendering so late or missing menu graphics do not crash the app.
- Fixed Android Freeplay backcard loading so missing bitmap data does not kill the state.
- Fixed Android packaging so the APK uses fixed landscape orientation.
- Verified the Android APK installs, opens, plays music, and reaches the main menu in landscape.
- Fixed Android/emulator menu input being blocked when an external input device is detected.
- Hardened Android song audio loading so failed instrumental or vocal loads log cleanly instead of breaking PlayState.
- Fixed Stage Editor `.fnfs` zip loading for asset names with dots in the filename.
- Fixed Stage Editor animated object exports saving stale animation data after replacing or failing to add an animation.
- Fixed Stage Editor animated object JSON ordering so saved animations follow the real animation list.
- Fixed Stage Editor animation editing so graphic/frame/animation changes mark the stage as unsaved.
- Hardened Stage Editor object loading against missing animation fields, missing bitmap entries, and null offsets.
- Fixed the Android x86_64 Lime/SDL Java mismatch that caused an immediate startup crash in the emulator.
- Reduced Android-only menu and Freeplay rendering costs without changing desktop visuals.
- Fixed Android Unlimited FPS freezing the app by replacing the invalid zero-rate path with a safe high software ceiling.
- Removed the unintended built-in Options entry from the pause menu; Lua scripts can still add one when requested.
- Made the pause Options example opt-in so installing `mod-example` does not change the pause menu by default.
- Fixed Android Open Data Folder to open LuaSlice's external data directory through the system file picker.
- Updated Android Unlimited FPS detection to check all refresh rates supported by the display and hide the option on 60 Hz-only devices.
- Hardened Stage Editor stage and animated-object loading against missing props, scroll values, and animation arrays.
- Verified the Android title screen, main menu, Options, Freeplay, gameplay, and improved FPS in the emulator.
- Verified the Windows Stage Editor build after the latest fixes.
- Verified final Android and Windows builds with Save Data Options, refresh-rate detection, ZIP-only examples, and the Open Data Folder fix.
- Fixed Clear Songs Data leaving Story Mode level and Tutorial scores behind while only clearing Freeplay scores.
- Fixed Main Menu input remaining active during item transitions, which allowed another item to be selected before the first transition finished.
- Fixed Android launcher icons so builds use `art/icons/builds/android/IconAndroid.png` instead of expecting a missing adaptive-icon resource pack.

## [0.0.3] - 2026-06-18

### Added

- Added a cleaner Lua manager layer for options, menus, shaders, and Lua error windows.
- Added real Lua Options menu support, including saved checkboxes and page positioning.
- Added Lua main menu support so scripts can insert real main menu entries and open base game menus or custom `.hx/.hxc` states.
- Added Lua image menu helpers for simple custom menu layouts.
- Added `mod-example.zip` alongside the RAR example package for easier sharing.

### Changed

- Updated the main menu version text to `V-slice: v0.8.5 | LuaSlice: v0.0.3`.
- Reworked the Lua support notes into `CHANGELOG - ENGINE.md` so the API list and engine changes live in one place.
- Improved Lua error reports with cleaner Lua-only formatting, source file lists, and practical suggestions.

### Fixed

- Fixed Lua hot reload so F5 and `reloadLuaScripts()` both rescan scripts safely.
- Fixed Lua API errors from bad fields, missing optional event fields, broken hooks, and unsafe reflection calls.
- Fixed Lua-created objects not always cleaning up correctly after reloads or script errors.
- Fixed menu and options Lua scripts loading in PlayState instead of only in their matching menus.
- Fixed Lua main menu entries with bad atlases or custom state targets failing too hard.
- Fixed Lua error reports so they show script line numbers when Lua provides them.
- Reduced repeated Lua error popups so bad scripts do not keep hurting FPS or memory.
- Improved Lua error popup wording so it clearly says which script file needs fixing.
- Fixed title screen cleanup and reduced extra work during title/menu updates.

## [0.0.2] - 2026-06-17

### Added

- Added direct Lua scripting support through hxlua.
- Added `.lua` isolated scripts.
- Added `.luag` global scripts.
- Added F5 Lua hot reload in PlayState.
- Added `reloadLuaScripts()` for hot reload from Lua.
- Added Lua error popup windows instead of hard crashes.
- Added Lua crash/error reports in `logs/lua`.
- Added safer `setEventField()` behavior so bad fields do not break the engine.
- Added more example scripts to `mod-example.rar`.
- Added LuaSlice credits:
  - `Fla-man_OFFICAL`

### Changed

- Documented how the engine finds and loads `.lua` and `.luag` scripts.
- Renamed `All the things Supported - Engine.txt` to `Lua API Support - Engine.txt`.
- Made the Lua support document more professional.
- Changed the main menu version text for LuaSlice.

### Removed

- Removed the visible `Login to NG` option from the options menu.

### Fixed

- Fixed several Lag Adjustment / Offset Calibration bugs.
- Fixed the first calibration notes not appearing correctly.
- Fixed broken Lua scripts being able to hard-crash the game in more cases.

## [0.0.1] - 2026-06-16

### Added

- Started LuaSlice as a V-Slice `v0.8.5` engine fork.
- Added the first LuaSlice source/package cleanup work.
- Added the first Lua API planning notes.
