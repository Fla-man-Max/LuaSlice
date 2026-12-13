# LuaSlice Lua API

## Online 1v1 — 2026-12-07

Scripts can react to online matches. Each player plays the song on their own, and the scores are shared while you play.

- `isOnline` is a global that is `true` while an online song is playing and `false` everywhere else. The game sets it again before every hook, so changing it from Lua does nothing.
- `onOnlineConnect()` runs when the game connects to the online server (state scripts of the lobby) and again when an online song starts (song scripts).
- `onOnlineDisconnect(reason)` runs when the other player leaves or the connection drops. `reason` is `"quit"` (they quit from the pause menu), `"left"` (they left the room), `"disconnected"` (their connection dropped) or `"connection"` (your own connection to the server dropped).
- `onOpponentScore(score, accuracy, combo, misses)` runs about 10 times a second during an online song, every time the other player's numbers arrive. `accuracy` is a percent from 0 to 100.
- `onOnlineMatchEnd(won)` runs on the results screen once both results are known. `won` is `true` when you won and `false` when you lost or it was a draw.

Botplay and practice mode are always off in online songs, so `setBotplay` and `setPracticeMode` do nothing there.

```lua
function onOpponentScore(theirScore, accuracy, combo, misses)
  if isOnline and theirScore > score then
    debugPrint('They are ahead!')
  end
end

function onOnlineMatchEnd(won)
  debugPrint(won and 'GG, you won' or 'GG')
end
```

## Shader uniforms — 2026-11-29

A shader loaded from Lua can use these uniforms. The game fills them in from the song, the same way it does for `time`, so you don't set them yourself:

- `iBeat`, `uBeat` or `u_beat` is the current beat.
- `iStep`, `uStep` or `u_step` is the current step.
- `iBPM`, `uBPM` or `u_bpm` is the song's BPM.
- `u_time` and `iGlobalTime` work like `time`.

## Scripting events — 2026-10-20

Gameplay and menu events reach the original Lua API through `onEvent(type, payload)` and their named hooks, including note, song, countdown, pause and dialogue callbacks. Beat, step and focus hooks retain their existing arguments and are not dispatched twice. Payloads contain plain data rather than live scene objects; arrays and string-keyed Maps are copied, and cyclic/deep values are limited.

`onNoteHoldDrop(payload)` includes `payload.holdNote` with `strumTime`, numeric `direction`, `sustainLength`, `fullSustainLength`, `hitNote` and `missedNote`. It is a snapshot, not the live sustain sprite.

HScript can send a custom event:

```haxe
import funkin.modding.events.ScriptEvent.CustomScriptEvent;
import funkin.play.PlayState;

var event = new CustomScriptEvent("my-mod:phase", true);
event.data.set("phase", 2);
PlayState.instance.dispatchEvent(event);
trace(event.eventCanceled);
```

Receive it in `.lua` or `.luag`:

```lua
function onCustom(id, data, payload)
    if id == 'my-mod:phase' and data.phase == 2 then
        cancelEvent()
    end
end
```

`stopEventPropagation()` stops later event recipients. Cancellation alone does not. Lua data is a snapshot; use existing event helpers to change or cancel the native event. Psych scripts use the separate `onCustom(id, data)` hook and return `Function_Stop` to cancel.

SScript and NxScript receive `onCustom(event)` with the native event and its mutable `data` Map. HScript subclasses override `onCustom(event)` in the same way.

Scripted characters may override `getAssetPath()`, `getCharacterAnimations()`, `getBaseScale()` and `getHealthIconData()` without replacing the shared character configuration. These hooks are used by Sparrow, Packer, Animate Atlas, Multi-Sparrow and Multi-Animate renderers. For example:

```haxe
import funkin.play.character.SparrowCharacter;

class SmallSenpai extends SparrowCharacter
{
    public function new(id)
    {
        super("senpai");
    }

    override function getBaseScale()
    {
        return 3;
    }
}
```

## Native scripting update — 2026-09-28

Windows, Linux and Android use LuaJIT through `hxluajit` and `hxluajit-wrapper`. The old/raw API, Psych-style aliases, and LuaSlice helpers remain supported. Helpers do not require a new language or rewritten scripts. `.lua` stays isolated, `.luag` keeps its shared environment, and the separate Psych `.luap`/`.luapg` loader keeps its existing rules. NxScript is unchanged.

### Properties: all three styles work

```lua
setProperty('boyfriend.x', 700)
setProperties('boyfriend', {x = 700, alpha = 0.4})
setProperties({
    ['boyfriend.x'] = 700,
    ['boyfriend.alpha'] = 0.4,
    ['camGame.zoom'] = 1.1
})

local values = getProperties({'boyfriend.x', 'camGame.zoom'})
debugPrint(values['boyfriend.x'])
property.setMany('boyfriend', {alpha = 1})
property.setMany({['camGame.zoom'] = 1})
local health = property.ref('health')
health.set(1)
debugPrint(health.get())
```

Bulk setters return false if an assignment fails, report its path, and continue the remaining assignments. Getters omit missing/nil values from Lua tables. Paths are resolved against current objects each time; character replacements do not leave stale cached object references. `property.getMany` is the same bulk getter.

### Sprite, sound, shader, and tween helpers

```lua
sprite.create('background', {
    image = 'stage/bg', x = -400, y = -200, scale = 1.2,
    alpha = 0.8, visible = true, antialiasing = true,
    camera = 'game', layer = 'background'
})
sound.play('confirm', 'confirmMenu', 0.8, false)
sound.play('confirm', 'confirmMenu', {volume = 0.8, pitch = 1.2, looped = false})
shader.configure('glitch', {amount = 0.4, enabled = true})
tween.to('boyfriend', {alpha = 0.5}, 1, {ease = 'quadOut', tag = 'fade'})
tween('rawFade', 'boyfriend', {alpha = 1}, 1, 'linear')
```

Shader configuration uses already-created shaders and their actual uniform names. Numbers use float setters, booleans use boolean setters, and numeric tables use float-array setters; use the existing raw integer/color setters where those types are required. Positional sound arguments, raw tween calls, `doTweenX`, timers, sprite aliases, and shader APIs remain available.

### SScript helpers (optional)

The pinned SScript interpreter supports string-keyed Haxe Map literals. `.ss` and `.ssg` retain their existing loading rules; each script still has its own interpreter. Their global suffix controls where they load, not a newly shared variable namespace.

```haxe
function onCreate():Void
{
    playState.camGame.zoom = 1.1;
    boyfriend.alpha = 1;
    setProperties([
        "boyfriend.x" => 700,
        "boyfriend.alpha" => 0.4,
        "camGame.zoom" => 0.5
    ]);
    setProperties("boyfriend", {alpha: 1});
    configure(playState.camGame, {zoom: 1.1, alpha: 1.0});
    tween(playState.camGame, {zoom: 1}, {duration: 0.5, ease: "quadOut"});
    var values = getProperties(["boyfriend.x"]);
    trace(values.get("boyfriend.x"));
}
```

Direct Haxe-style access and `state`, `game`, `playState`, `FlxG`, `Paths`, `Preferences`, `Conductor`, `Save`, and `Json` remain available. Character/camera aliases are refreshed before hooks. Helper tweens are cancelled when their script is destroyed. A failing hook is reported with its script path and disabled for that script instance; other scripts continue.

### Coroutine tasks

```lua
local id = task.run(function()
    task.wait(1)
    character.playAnim('boyfriend', 'hey', true)
    task.wait(0.5)
    property.set('camGame.zoom', 1.1)
end)
```

`task.wait` yields a real Lua coroutine; it does not block the game thread. Delays use update time in seconds. `task.wait(0)` resumes on a later update, not recursively in the same tick. `task.cancel(id)` cancels a pending task. Tasks disappear on script-manager reload/destruction; errors stop only the affected task and report its script path. Tasks do not make arbitrary non-yielding Lua code asynchronous.

### Runtime information, profiling, and editor definitions

```lua
debugPrint(LuaSlice.runtimeInfo().runtime, LuaSlice.runtimeInfo().jit)
LuaSlice.profiler.start()
local measurements = LuaSlice.profiler.snapshot()
LuaSlice.profiler.stop()
LuaSlice.api.writeDocs('LuaSlice Lua API.md')
LuaSlice.api.writeLuaLS('LuaSlice API.d.lua')
```

Profiling is off by default. Snapshots contain cumulative hook timings (`totalMs`, `averageMs`, `calls`, `errors`), LuaSlice bridge-call counts, and property read/write counts. `averageMs` is per hook call, not per rendered frame; counters cover the LuaSlice/SScript services, not the separate Psych bridge. Start resets the counters; stop retains results. SScript can use `ScriptProfiler.start()`, `snapshot()`, and `stop()`. Runtime JIT status is queried from LuaJIT rather than assumed.

LuaLS definitions are generated from the existing helper metadata, including both `setProperties` overloads. They describe the registered helper entries, not an exhaustive typed model of every engine object. No measured performance improvement is implied by switching runtimes.

LuaSlice supports isolated `.lua` scripts and global `.luag` scripts. Lua is enabled by default on native C++ builds. Use `-DNO_LUA` only if you need a build without Lua.

## Current API Audit
- This document is audited against the Lua API included with the LuaSlice v0.8.6 port.
- The current native bridge exposes 241 registered functions, plus the helper layer in `LuaApiPrelude.hx`.
- Functions removed from the current bridge are not listed here.
- Compatibility aliases are listed only when the current helper or native bridge still defines them.
- Use `LuaSlice.api.list()` inside the game to inspect the API available in the running build.
- Use `LuaSlice.api.find('functionName')` to inspect one function before depending on it.
- Native file access and native video playback are unavailable on HTML5.

## Script Types
- `.lua`: isolated script environment.
- `.luag`: global shared script environment.
- `.luag` is best for shared modules, global toggles, and compatibility helpers.
- `.ss`: isolated SScript with Haxe-style syntax.
- `.ssg`: global SScript loaded for every matching state.
- `.nx`: isolated NxScript bytecode script.
- `.nxg`: global NxScript loaded for every matching state.

LuaSlice uses the real SScript and NxScript interpreters. AngelScript is not disguised as another language: `.as` and `.asg` are not loaded unless a genuine, cross-platform AngelScript backend is added.

## Main Script Folders

On Windows and Linux, `mods/` is next to the game executable. On Android, it's under `Android/data/me.luaslice/files/mods/`. These paths are for LuaSlice's own scripts; see [the Psych API guide](CHANGELOG%20-%20PSYCH%20API.MD) for `.luap` and `.luapg`.

- `mods/global.lua`
- `mods/global.luag`
- `mods/scripts/global.lua`
- `mods/scripts/global.luag`
- `mods/scripts/*.lua`
- `mods/scripts/*.luag`
- `mods/scripts/lua/*.lua`
- `mods/scripts/luag/*.luag`
- `mods/scripts/menu/*.lua`
- `mods/scripts/menu/*.luag`
- `mods/scripts/options/*.lua`
- `mods/scripts/options/*.luag`
- `mods/scripts/pause/*.lua`
- `mods/scripts/pause/*.luag`
- `mods/scripts/freeplay/*.lua`
- `mods/scripts/freeplay/*.luag`
- `mods/scripts/story/*.lua`
- `mods/scripts/story/*.luag`
- `mods/scripts/results/*.lua`
- `mods/scripts/results/*.luag`
- `mods/scripts/characters/CharacterId.lua`
- `mods/scripts/characters/CharacterId.luag`
- `mods/scripts/song-SongId.lua`
- `mods/scripts/song-SongId.luag`
- `mods/scripts/stage-StageId.lua`
- `mods/scripts/stages/StageId.lua`
- `mods/<mod name>/scripts/*.lua`
- `mods/<mod name>/scripts/*.luag`
- `mods/<mod name>/scripts/lua/*.lua`
- `mods/<mod name>/scripts/luag/*.luag`
- `mods/<mod name>/scripts/menu/*.lua`
- `mods/<mod name>/scripts/options/*.luag`
- `mods/<mod name>/scripts/pause/*.luag`
- `mods/<mod name>/songs/SongId/script.lua`
- `mods/<mod name>/songs/SongId/script.luag`
- `mods/<mod name>/data/songs/SongId/script.lua`
- `mods/<mod name>/data/songs/SongId/script.luag`
- `mods/<mod name>/gameplay/songs/SongId/script.lua`
- `mods/<mod name>/gameplay/songs/SongId/script.luag`
- `mods/<mod name>/scripts/songs/SongId/script.lua`
- `mods/<mod name>/scripts/states/StateClass.lua`
- `mods/<mod name>/scripts/states/StateClass.luag`
- `mods/<mod name>/stages/StageId.lua`

For gameplay, use `mods/<mod name>/gameplay/songs/<songId>/` and enable the mod. The older `songs/<songId>/`, `data/songs/<songId>/` and `scripts/songs/<songId>/` locations also work. Matching filenames load once: mod priority comes first, then the Preview 4 folder within the same mod. The folder limits when the script runs; the extension controls its Lua environment. A `.luag` inside a song folder still only loads for that song.

Independent mods each keep their generic global scripts. Inside one mod, `scripts/global.lua` takes precedence over the legacy root `global.lua` alias; the same applies to `.luag`. Character-prefixed scripts only run for that character, not as generic globals.

Menu and class-scoped state scripts also run for each enabled mod, in mod order. Within one mod, the canonical class path wins over its legacy aliases. A disabled mod named `scripts` is not treated as the loose `mods/scripts` directory.

Shared `.luag` helpers are also discovered outside songs. Files in `scripts/menu`, `scripts/options`, `scripts/freeplay`, `scripts/story` and `scripts/results` belong to those screens. Class scripts use `scripts/states/<ClassName>.lua` or `.luag`; `PlayState` scripts use the gameplay manager, not a second menu manager.

`onCreatePost` runs after the screen is created. Use it when accessing built-in menu items. Lua-created sprites, text and menus belong to the screen that loaded the script and are removed with it. Shared variables belong to that manager's lifetime; changing screens creates a new environment rather than preserving arbitrary Lua globals forever.

### SScript And NxScript Folders

- `mods/global.ssg` and `mods/global.nxg`
- `mods/scripts/global.ssg` and `mods/scripts/global.nxg`
- Global `.ssg` and `.nxg` files anywhere below `mods/scripts`
- `mods/StateClass.ss` and `mods/StateClass.nx`
- `mods/scripts/StateClass.ss` and `mods/scripts/StateClass.nx`
- `mods/scripts/states/StateClass.ss` and `mods/scripts/states/StateClass.nx`
- `mods/SongId.ss` and `mods/SongId.nx`
- `mods/scripts/songs/SongId.ss` and `mods/scripts/songs/SongId.nx`
- Local `.ss` and `.nx` files below `mods/scripts/gameplay` in PlayState
- The same paths inside every enabled mod folder

SScript and NxScript receive `state`, `game`, and `playState`, plus `FlxG`, `Paths`, `Preferences`, `Conductor`, `Save`, and `Json`. Supported hooks include `onCreate`, `onUpdate`, `onFocusGained`, `onFocusLost`, `onStepHit`, `onBeatHit`, and `onDestroy`.

## Script Examples

### Small Lua Song Script

To run a script only during Tutorial, place it at `mods/<mod name>/data/songs/tutorial/script.lua` in an enabled mod. Use the song's chart ID for the folder name.

```lua
function onCreate()
    debug.info('Loaded ' .. songName)
    window.setTitle('LuaSlice - ' .. songName)
end

function onBeatHit(beat)
    if beat % 4 == 0 then camera.setZoom('game', 1.03) end
end
```

### Lua Sprite

```lua
function onCreate()
    sprite.create('backdrop', 'my-mod/images/backdrop', -100, -50)
    sprite.set('backdrop', { alpha = 0.8, scale = 1.2 })
    sprite.setLayer('backdrop', 'background')
end
```

### Lua Timer And Tween

```lua
function onSongStart()
    timer.after(1, function()
        tween.to('camHUD', { alpha = 0.5 }, 0.4, {
            tag = 'hudFade',
            ease = 'quadOut'
        })
    end)
end
```

### Lua Save Value

```lua
function onCreate()
    local visits = save.get('visits', 0)
    save.set('visits', visits + 1)
    save.flush()
end
```

### Lua Note Kind

```lua
function onNoteHit(event)
    if event.note == nil then return end
    if event.note.kind == 'Heal Note' then addHealth(0.08) end
end

function onNoteMiss(event)
    if event.note == nil then return end
    if event.note.kind == 'Heal Note' then addHealth(-0.12) end
end
```

### SScript State Script

```haxe
function onCreate():Void
{
  trace('LuaSlice state script loaded');
}

function onBeatHit(beat:Int):Void
{
  if (beat % 4 == 0 && playState != null) playState.camGame.zoom = 1.03;
}
```

### NxScript State Script

```nx
func onCreate() {
    trace("NxScript state loaded")
}

func onBeatHit(beat) {
    if (beat % 4 == 0 && playState) playState.camGame.zoom = 1.03
}
```

## Advanced Script Examples

### Lua Custom Options Page

```lua
function onCreate()
    options.page('visualOptions', {
        name = 'Visual Options',
        position = 2,
        items = {
            { type = 'checkbox', key = 'particles', name = 'Particles', default = true },
            { type = 'number', key = 'particleCount', name = 'Particle Count', min = 0, max = 100, step = 5, default = 40 },
            { type = 'enum', key = 'color', name = 'Color', values = { 'Pink', 'Blue', 'Green' }, default = 'Pink' }
        }
    })
end
```

### Lua Menu

```lua
function onCreate()
    makeLuaMenuSimple('creditsMenu', { 'About', 'Back' }, 80, 120, 44)
end

function onLuaMenuAccept(menuId, index, label)
    if menuId ~= 'creditsMenu' then return end
    if label == 'About' then debug.info('This menu was created from Lua.') end
    if label == 'Back' then removeLuaMenu('creditsMenu') end
end
```

### Lua Animated Stage Object

```lua
function onCreate()
    loadSparrow('dancer', 'my-mod/images/dancer', 500, 250)
    addAnimByPrefix('dancer', 'idle', 'Dancer Idle', 24, true)
    addAnimByPrefix('dancer', 'hey', 'Dancer Hey', 24, false)
    setObjectZIndex('dancer', LuaSlice.layers.characters)
    playAnim('dancer', 'idle', true)
end

function onBeatHit(beat)
    if beat % 8 == 0 then playAnim('dancer', 'hey', true) end
end
```

### Lua Camera Shader With Cleanup

```lua
function onCreate()
    if not shader.make('gray', 'my-mod/shaders/grayscale.frag') then return end
    setShaderFloat('gray', 'amount', 0)
    setLuaCameraShader('gray', 'game')
end

function onSongStart()
    shader.tween('gray', 'amount', 0, 1, 1, 'quadInOut', 'grayAmount')
end

function onDestroy()
    removeLuaCameraShader('game')
    destroyShader('gray')
end
```

### Lua Group Of Objects

```lua
function onCreate()
    group.create('lights')
    for i = 1, 4 do
        local tag = 'light' .. i
        sprite.create(tag, 'my-mod/images/light', 160 * i, 100)
        group.add('lights', tag)
    end
    group.setAlpha('lights', 0.6)
end

function onSongStart()
    group.tween('lights', { alpha = 1 }, 0.5, { ease = 'quadOut', tag = 'lightsIn' })
end
```

## Require Paths
- `mods/?.lua`
- `mods/?.luag`
- `mods/?/init.lua`
- `mods/?/init.luag`
- `mods/scripts/?.lua`
- `mods/scripts/?.luag`
- `mods/scripts/?/init.lua`
- `mods/scripts/?/init.luag`
- `mods/<mod name>/?.lua`
- `mods/<mod name>/?.luag`
- `mods/<mod name>/?/init.lua`
- `mods/<mod name>/?/init.luag`
- `mods/<mod name>/script/?.lua`
- `mods/<mod name>/script/?.luag`
- `mods/<mod name>/scripts/?.lua`
- `mods/<mod name>/scripts/?.luag`

## Hot Reload
- `F5` reloads Lua in PlayState.
- `reloadLuaScripts()` requests the same reload from Lua.
- `onReload()` runs after reload.
- Lua-created sprites, text, sounds, tweens, timers, menus, shaders, and registered objects are cleaned before reload.

## LuaSlice Chart Events
- `PreloadResource`
- `ChangeCharacter` with optional `preload`
- `ChangeStage` with optional `preload`
- `FocusCamera` with fixed-position or character-follow targeting
- `ZoomCamera`, `SetCameraBop`, and `SetTargetBopSpeed`
- `PlayAnimation` for characters and named stage objects
- `PlayAudio` with `play`, `resume`, `volume`, `pause`, and `stop` actions
- `Overlay` and `Blackout`
- `HealthDrain` with Player/Opponent targeting and optional score changes
- `HUDFade` with Both, Player, and Opponent targeting for icons, notes, and strumlines
- `PlayDialogue`
- `PlayCountdown`
- `CameraFlash` and `CameraShake`
- `StageObjectControl`
- `ScrollSpeed` with optional `returnToOriginal`

These are normal Chart Editor events. File fields use explicit paths and start at `assets/` by default. Character targets use BF, Dad, or GF choices and named stage objects use the Object target. Play Dialogue lists available conversation JSON files, preloads their music, speakers, and dialogue boxes, then releases them when the conversation closes. F5 and song retries remove active event effects before the song is restored. Change Character reloads the character script when the same slot changes more than once. The removed Shader chart event is not part of this list; Lua shader APIs remain available to scripts.

### Following a moving character

In a Focus Camera event, enable **Camera Follow Character** and choose Player, Opponent, or Girlfriend. The camera keeps the character's camera offsets and follows position changes from scripts and tweens, including while the event's camera transition is running. Leaving the checkbox off keeps the fixed-focus behavior used by older charts.

Another Focus Camera event replaces the target. Explicit scripted camera positioning takes over from character tracking.

### Play Animation notes

Choose `play_animation` in Note Data. Set Character Target, the exact Animation Name (or its configured atlas prefix), and Force Animation. Auto targets the owner of the note; Player, Opponent, and Girlfriend select a particular character. Existing named-prop targets in charts are still supported.

Force Animation restarts the requested animation immediately. With it off, the character's normal interruption rules apply. The note keeps normal scoring and does not also trigger the usual directional singing animation. Missing characters or animations are logged without stopping the song. Holds trigger the animation on the initial hit, not on each hold segment.

Saved parameter names remain `target`, `animation`, and `force`. Older charts using numeric force values still load.

## Script Folder Rules
- `scripts/lua` loads `.lua` only.
- `scripts/luag` loads `.luag` only.
- `scripts/menu` loads in the Main Menu.
- `scripts/options` loads in Options.
- `scripts/pause` loads in PlayState and can configure the pause menu.
- `scripts/freeplay`, `scripts/story`, and `scripts/results` load for their matching screens.
- `scripts/characters/CharacterId` loads when that Player, Opponent, or Girlfriend becomes active.
- Chart Editor Playtest's `Enable Song Scripts` controls song-scoped `.hxc` and `.luag` scripts, not `.lua` scripts.
- PlayState also scans `modules`, `module`, `ui`, `UI`, `gameplay`, `opponent`, `player`, `songs`, `stages`, `characters`, `events`, `notekinds`, `players`, `shaders`, `dialogue`, and `levels` under each scripts folder.

## Globals
- `luaSupportVersion`
- `luaScriptCount`
- `luaGlobalScriptCount`
- `luaIsolatedScriptCount`
- `songName`
- `songId`
- `difficultyName`
- `variationName`
- `stageId`
- `curBeat`
- `curStep`
- `songPosition`
- `health`
- `score`
- `combo`
- `botPlay`
- `practice`
- `isOnline`

## Hooks
- Lifecycle: `onCreate`, `onReload`, `onUpdate`, `onDestroy`, `onAdded`
- Timing: `onStepHit`, `onBeatHit`, `onSectionHit`
- Song: `onSongLoaded`, `onCountdownStart`, `onCountdownStep`, `onCountdownEnd`, `onSongStart`, `onSongEnd`, `onSongRetry`
- Notes: `onNoteIncoming`, `onNoteHit`, `onNoteMiss`, `onNoteHoldDrop`, `onGhostMiss`, `onNoteGhostMiss`
- Events: `onEvent`, `onCreateEvent`, `onUpdateEvent`, `onDestroyEvent`, `onSongEvent`
- State: `onStateCreate`, `onStateChangeBegin`, `onStateChangeEnd`, `onSubStateOpenBegin`, `onSubStateOpenEnd`, `onSubStateCloseBegin`, `onSubStateCloseEnd`
- Gameplay: `onPause`, `onResume`, `onGameOver`
- Online: `onOnlineConnect`, `onOnlineDisconnect`, `onOpponentScore`, `onOnlineMatchEnd`
- Input: `onKeyDown`, `onKeyUp`, `onFocusGained`, `onFocusLost`
- Dialogue: `onDialogueStart`, `onDialogueLine`, `onDialogueCompleteLine`, `onDialogueSkip`, `onDialogueEnd`
- Completion: `onTweenCompleted`, `onTimerCompleted`
- Menus: `onLuaMenuChange`, `onLuaMenuAccept`, `onLuaMenuCancel`, `onLuaMainMenuAccept`, `onPauseMenuCreate`, `onLuaPauseMenuAccept`, `onLuaOptionChanged`
- Screens: `onFreeplayCreate`, `onFreeplayUpdate`, `onFreeplayClose`, `onStoryCreate`, `onStoryUpdate`, `onStoryClose`, `onResultsCreate`, `onResultsUpdate`, `onResultsClose`

## New Helper API

### Docs
- `LuaSlice.version`
- `LuaSlice.versionAtLeast(version)`
- `requiresLuaSlice(version)`
- `LuaSlice.api.list(category?)`
- `LuaSlice.api.find(name)`
- `LuaSlice.api.docs()`
- `LuaSlice.api.writeDocs(path?)`

### Debug
- `debug.print(message)`
- `debug.info(message)`
- `debug.warn(message)`
- `debug.error(message)`

### Properties
- `property.get(path)`
- `property.set(path, value)`
- `property.setMany(target, values)`
- `property.ref(path)`

### Window
- `window.setTitle(title)`

### Sprites
- `sprite.create(tag, data, x?, y?)`
- `sprite.add(tag, options?)`
- `sprite.remove(tag)`
- `sprite.exists(tag)`
- `sprite.set(tag, values)`
- `sprite.setAlpha(tag, value)`
- `sprite.setCamera(tag, camera)`
- `sprite.setLayer(tag, layer)`

Named layers:
- `background`
- `stage`
- `characters`
- `foreground`
- `hud`
- `top`

### Groups
- `group.create(name)`
- `group.add(name, tag)`
- `group.each(name, callback)`
- `group.set(name, values)`
- `group.setAlpha(name, alpha)`
- `group.setLayer(name, layer)`
- `group.tween(name, values, duration, options?)`
- `group.remove(name, tag?)`

### Camera
- `camera.setZoom(cameraName, zoom)`
- `camera.flash(cameraName, color, duration)`
- `camera.shake(cameraName, intensity, duration)`
- `camera.tween(cameraName, values, duration, ease?)`

### Characters And Stages
- `character.exists(target)`
- `character.playAnim(target, animation, force?, reversed?, frame?)`
- `stage.exists(id)`
- `stage.change(id)`
- `option.exists(key)`

### Shaders
- `shader.init(name, tag?)`
- `shader.make(tag, path, vertex?)`
- `shader.apply(target, tag)`
- `shader.remove(target)`
- `shader.exists(tag)`
- `shader.setColor(tag, property, color)`
- `shader.tween(tag, property, from, to, duration, ease?, tweenTag?)`
- `initLuaShader(name, tag?)`
- `makeLuaShader(tag, pathOrSource?, vertexPathOrSource?)`
- `setLuaShader(tag, target)`
- `setShaderOnSprite(sprite, tag)`
- `removeLuaShader(target)`
- `setLuaCameraShader(tag, camera?)`
- `removeLuaCameraShader(camera?)`
- `setLuaShaderFloatSimple(tag, name, value)`
- `setShaderColor(tag, property, color)`

Named stage objects can be targeted with `object:<name>`, for example `setShaderOnSprite("object:streetLamp", "rim")`. `DropShadowShader` supports `color`, `angle`, `distance`, `strength`, `threshold`, `antialiasAmt`, `baseHue`, `baseSaturation`, `baseBrightness`, `baseContrast`, and `maskThreshold`.

### Save
- `save.get(key, fallback?)`
- `save.set(key, value)`
- `save.flush()`
- `getLuaSave(key, fallback?)`
- `setLuaSave(key, value)`
- `flushSave()`

### Sound
- `sound.play(tag, key, volume?, looped?)`
- `sound.stop(tag)`
- `sound.exists(tag)`

### Scripts
- `script.disableHook(name)`
- `script.enableHook(name)`
- `script.getName()`
- `script.getPath()`
- `script.reload()`
- `script.stop()`
- `script.setPriority(priority)`
- `disableLuaHook(name)`
- `enableLuaHook(name)`

### Tweens And Timers
- `tween.to(target, values, duration, options?)`
- `tween.cancel(tag)`
- `tween.pause(tag)`
- `tween.resume(tag)`
- `timer.after(delay, callback)`
- `timer.every(delay, callback)`

### Song Events
- `song.getPosition()`
- `song.atBeat(beat, callback)`
- `song.atStep(step, callback)`
- `song.betweenBeats(firstBeat, lastBeat, callback)`
- `event.on(name, callback)`
- `event.once(name, callback)`
- `event.once(name, value, callback)`

### Options Schema
- `options.page(id, config)`

The config accepts `name`, `position`, and an `items` array containing `checkbox`, `number`, or `enum` entries. The older simple option helpers remain supported.

### Menus
- `addLuaMainMenu(id, position, target, assetPath?, animName?)`
- `makeLuaMenuSimple(id, items, x?, y?, spacing?)`
- `makeLuaImageMenuSimple(id, items, x?, y?, spacing?)`

## Raw Bridge API

### Core
- `debugPrint(message)`
- `luaTrace(message)`
- `debugInfo(message)`
- `debugWarn(message)`
- `debugError(message)`
- `reloadLuaScripts()`
- `setLuaWindowTitle(title)`
- `getCurrentLuaScriptPath()`
- `stopCurrentLuaScript()`
- `setCurrentLuaScriptPriority(priority)`
- `jsonParse(text)`
- `jsonStringify(value, indentation?)`
- `fileExists(path)`
- `directoryExists(path)`
- `readTextFile(path)`
- `writeTextFile(path, text)`
- `randomFloat(min?, max?)`
- `randomInt(min?, max?)`
- `openLuaState(target, args?)`
- `openLuaSubState(target, args?)`

### Event Control
- `getCurrentEvent()`
- `getEventField(path)`
- `setEventField(path, value)`
- `cancelEvent()`
- `stopEventPropagation()`

### Reflection And Objects
- `getProperty`
- `setProperty`
- `setProperties`
- `getPropertyRef`
- `setPropertyRef`
- `objectExists`
- `getObjectProperty`
- `setObjectProperty`
- `callMethod`
- `classExists`
- `getStaticProperty`
- `setStaticProperty`
- `callStatic`
- `createInstance`
- `storeObject`
- `forgetObject`
- `addObjectToState`
- `removeObjectFromState`
- `destroyObject`
- `getArrayLength`
- `getArrayItem`
- `setArrayItem`

### Input
- `keyPressed(key)`
- `keyJustPressed(key)`
- `keyJustReleased(key)`
- `mouseX()`
- `mouseY()`
- `mousePressed()`
- `mouseJustPressed()`
- `mouseJustReleased()`

### Song And PlayState
- `getSongPosition`
- `getBeat`
- `getStep`
- `getSongName`
- `getDifficulty`
- `getVariation`
- `getStageId`
- `changeStage`
- `changeCharacter`
- `getPlaybackRate`
- `setPlaybackRate`
- `getScrollSpeed`
- `setScrollSpeed`
- `getChartNotes`
- `getChartEvents`
- `setBotplay`
- `setPracticeMode`
- `getPreference`
- `setPreference`
- `getHealth`
- `setHealth`
- `addHealth`
- `getScore`
- `setScore`
- `addScore`
- `getCombo`
- `setCombo`
- `getAccuracy`
- `getTallies`
- `setVocalsVolume`
- `startCountdown`
- `startConversation`
- `endSong`
- `restartSong`

### Strumlines
- `setStrumlinePosition(target, x, y)`
- `setStrumlineAlpha(target, alpha)`
- `setStrumlineVisible(target, visible)`
- `setStrumlineNotePosition(target, direction, x, y)`
- `playStrumlineAnimation(target, direction, animation)`

Strumline targets are `player`, `opponent`, or `dad`. Directions use `0` through `3`. Animation names are `static`, `press`, `confirm`, `holdConfirm`, or `splash`.

### Screen
- `getScreenWidth`
- `getScreenHeight`
- `setFullscreen`
- `getMemoryUsageMB`
- `getDebugDisplayVisible`
- `setDebugDisplayVisible`

### Sprites And Text
- `addSprite(tag, asset, x?, y?, camera?, zIndex?, animated?)`
- `loadGraphic`
- `loadSparrow`
- `makeSolidSprite(tag, x?, y?, width?, height?, color?, camera?, zIndex?)`
- `removeSprite`
- `setSpriteCamera`
- `addText`
- `setText`
- `setTextFormat`
- `removeText`
- `setObjectCamera`
- `setObjectPosition`
- `getObjectX`
- `getObjectY`
- `getObjectWidth`
- `getObjectHeight`
- `getObjectAlpha`
- `getObjectVisible`
- `getObjectAngle`
- `setObjectScale`
- `setObjectSize`
- `setObjectAlpha`
- `setObjectVisible`
- `setObjectAngle`
- `setObjectColor`
- `setObjectVelocity`
- `setObjectAcceleration`
- `setObjectScrollFactor`
- `setObjectZIndex`
- `screenCenter`
- `killObject`
- `reviveObject`
- `addAnimByPrefix`
- `playAnim`
- `hasAnim`

### Lua Options
- `defineLuaOption`
- `getLuaOption`
- `setLuaOption`
- `hasLuaOption`
- `luaStageExists`
- `removeLuaOption`
- `getLuaOptions`
- `createLuaOptionPage`
- `addLuaCheckbox`
- `addLuaNumber`
- `addLuaEnum`

### Lua Menus And Pause
- `createLuaMenu`
- `createLuaImageMenu`
- `addLuaMainMenuItem`
- `configureLuaPauseMenu`
- `setLuaPauseOptions`
- `setLuaPauseOptionsBehavior`
- `setLuaPauseMenuItem`
- `setLuaMenuItems`
- `setLuaMenuPosition`
- `showLuaMenu`
- `hideLuaMenu`
- `removeLuaMenu`
- `getLuaMenuSelected`

Pause item targets include `resume`, `restartSong`, `changeDifficulty`, `practiceMode`, `exitToMenu`, `options`, `callback`, and custom `.hx` or `.hxc` state classes. Pause-opened Options behavior can be configured with `hideExit` and `howExit`.

### Shader Bridge
- `initLuaShaderRaw`
- `initLuaShader`
- `makeLuaShader`
- `setLuaShader`
- `setShaderOnSprite`
- `createShader`
- `destroyShader`
- `luaShaderExists`
- `setShaderFloat`
- `setShaderFloatArray`
- `setShaderInt`
- `setShaderBool`
- `setShaderColor`
- `tweenShaderFloat`
- `applyShader`
- `clearShader`
- `applyCameraShader`
- `clearCameraShader`

### Audio And Video
- `playSound`
- `stopSound`
- `pauseSound`
- `resumeSound`
- `setSoundVolume`
- `soundExists`
- `playMusic`
- `stopMusic`
- `pauseMusic`
- `resumeMusic`
- `setMusicVolume`
- `playVideo`
- `pauseVideo`
- `resumeVideo`
- `finishVideo`
- `isVideoPlaying`

### Raw Tweens And Timers
- `tween`
- `cancelTween`
- `pauseTween`
- `resumeTween`
- `runTimer`
- `cancelTimer`

### Cameras
- `setCamZoom`
- `cameraFlash`
- `cameraFade`
- `cameraShake`
- `setCameraZoom`
- `setCameraAlpha`
- `setCameraBgColor`
- `setCameraVisible`
- `setCameraPosition`
- `setCameraFollow`
- `setCameraBop`
- `setHealthBarColors`
- `resetCamera`
- `tweenCameraZoom`
- `tweenCameraToPosition`
- `cancelCameraTweens`
- `tweenScrollSpeed`
- `cancelScrollSpeedTweens`

### Paths
- `pathImage`
- `pathSound`
- `pathMusic`
- `pathFont`
- `pathFile`
- `pathJson`

### Compatibility Aliases
- `makeLuaSprite`
- `makeAnimatedLuaSprite`
- `makeGraphic`
- `addLuaSprite`
- `removeLuaSprite`
- `makeLuaText`
- `setTextString`
- `removeLuaText`
- `doTween`
- `doTweenX`
- `doTweenY`
- `doTweenAlpha`
- `doTweenAngle`
- `runTimer`
- `cancelTimer`

LuaSlice warns once when some old aliases are used, then keeps the script running.

## Additional Lua Examples

These examples can be copied into a `.lua` or `.luag` file. Asset keys omit the file extension unless the example says otherwise.

### Basic Song Script

```lua
function onCreate()
    debug.info('Loaded ' .. songName .. ' on ' .. difficultyName)
    window.setTitle('LuaSlice - ' .. songName)
end

function onBeatHit(beat)
    if beat % 4 == 0 then
        camera.setZoom('game', 1.03)
    end
end
```

### Create And Configure A Sprite

```lua
function onCreate()
    sprite.create('myBackdrop', {
        image = 'my-mod/images/backdrop',
        x = -100,
        y = -50,
        alpha = 0.8,
        scale = 1.2,
        camera = 'game',
        layer = 'background'
    })

    setObjectScrollFactor('myBackdrop', 0.4, 0.4)
end
```

### Animated Sparrow Sprite

```lua
function onCreate()
    loadSparrow('dancer', 'my-mod/images/dancer', 500, 250)
    addAnimByPrefix('dancer', 'idle', 'Dancer Idle', 24, true)
    addAnimByPrefix('dancer', 'hey', 'Dancer Hey', 24, false)
    setObjectZIndex('dancer', LuaSlice.layers.characters)
    playAnim('dancer', 'idle', true)
end

function onBeatHit(beat)
    if beat % 8 == 0 then playAnim('dancer', 'hey', true) end
end
```

### Groups

```lua
function onCreate()
    group.create('lights')
    for i = 1, 4 do
        local tag = 'light' .. i
        sprite.create(tag, 'my-mod/images/light', 160 * i, 100)
        group.add('lights', tag)
    end
    group.each('lights', function(tag)
        sprite.setCamera(tag, 'hud')
    end)
    group.setAlpha('lights', 0.6)
end

function onSongStart()
    group.tween('lights', { alpha = 1 }, 0.5, {
        ease = 'quadOut',
        tag = 'lightsIn'
    })
end
```

### Tweens With Completion Callbacks

```lua
function onCreate()
    sprite.create('logo', 'my-mod/images/logo', 100, 100)
    tween.to('logo', { x = 900, angle = 360 }, 2, {
        tag = 'logoMove',
        ease = 'cubeInOut',
        onComplete = function(tag)
            debug.info(tag .. ' finished')
            tween.to('logo', { alpha = 0 }, 0.4, { tag = 'logoFade' })
        end
    })
end
```

### Timers

```lua
function onSongStart()
    timer.after(1, function()
        camera.flash('hud', '#FFFFFF', 0.25)
    end)

    local flashes = 0
    timer.every(0.5, function(loopsLeft)
        flashes = flashes + 1
        debug.print('Timer tick ' .. flashes)
    end)
end
```

### Beat And Step Scheduling

```lua
function onCreate()
    song.atBeat(16, function()
        camera.shake('game', 0.01, 0.3)
    end)

    song.atStep(128, function()
        setHealth(1.5)
    end)

    song.betweenBeats(32, 48, function(beat)
        if beat % 2 == 0 then addScore(100) end
    end)
end
```

### Named Events

```lua
function onCreate()
    event.on('songStart', function()
        debug.info('The song started')
    end)

    event.once('beat', 64, function(beat)
        camera.flash('game', '#FF66CC', 0.5)
    end)

    event.on('update', function(elapsed)
        -- Keep update callbacks short because they run every frame.
    end)
end
```

### Save Data

```lua
local wins = 0

function onCreate()
    wins = save.get('exampleWins', 0)
end

function onSongEnd()
    wins = wins + 1
    save.set('exampleWins', wins)
    save.flush()
end
```

### Custom Options Page

```lua
function onCreate()
    options.page('exampleOptions', {
        name = 'Example Mod',
        position = 2,
        items = {
            {
                type = 'checkbox',
                key = 'showParticles',
                name = 'Particles',
                description = 'Show the example particles.',
                default = true
            },
            {
                type = 'number',
                key = 'particleAmount',
                name = 'Particle Amount',
                min = 0,
                max = 100,
                step = 5,
                default = 50
            },
            {
                type = 'enum',
                key = 'particleColor',
                name = 'Particle Color',
                values = { 'Pink', 'Blue', 'Green' },
                default = 'Pink'
            }
        }
    })
end
```

### Character And Stage Control

```lua
function onBeatHit(beat)
    if beat == 32 and character.exists('dad') then
        character.playAnim('dad', 'hey', true)
    end

    if beat == 64 and stage.exists('spookyMansion') then
        stage.change('spookyMansion')
    end
end
```

### Fragment Shader On A Camera

```lua
function onCreate()
    if shader.make('gray', 'assets/preload/shaders/grayscale.frag') then
        setShaderFloat('gray', 'amount', 0)
        setLuaCameraShader('gray', 'game')
    end
end

function onSongStart()
    shader.tween('gray', 'amount', 0, 1, 1, 'quadInOut', 'grayAmount')
end

function onDestroy()
    removeLuaCameraShader('game')
    destroyShader('gray')
end
```

### Shader On A Stage Object

```lua
function onCreate()
    if shader.init('rim-light', 'rim') then
        shader.apply('object:streetLamp', 'rim')
        setShaderColor('rim', 'color', '#77CCFF')
    end
end
```

### Sound Control

```lua
function onCreate()
    sound.play('rainLoop', 'my-mod/sounds/rain', 0.4, true)
end

function onPause()
    pauseSound('rainLoop')
end

function onResume()
    resumeSound('rainLoop')
end

function onDestroy()
    sound.stop('rainLoop')
end
```

### Safe Property Access

```lua
function onCreate()
    local hudAlpha = property.get('camHUD.alpha')
    debug.print('HUD alpha: ' .. tostring(hudAlpha))

    property.set('camHUD.alpha', 0.75)
    property.setMany('camGame', {
        zoom = 1.05,
        alpha = 1
    })
end
```

### Global `.luag` Helper

```lua
-- Put this in mods/scripts/luag/helpers.luag.
function pulseCamera(cameraName, amount, duration)
    cameraName = cameraName or 'game'
    amount = amount or 1.05
    duration = duration or 0.25
    camera.tween(cameraName, { zoom = amount }, duration, 'quadOut')
end
```

```lua
-- Any later Lua script can call the global helper.
function onBeatHit(beat)
    if beat % 4 == 0 then pulseCamera('game', 1.04, 0.2) end
end
```

### Version Guard And Error Handling

```lua
function onCreate()
    if not LuaSlice.versionAtLeast('0.0.8') then
        debug.error('This mod needs LuaSlice v0.0.8 or newer.')
        script.stop()
        return
    end

    local ok, message = pcall(function()
        sprite.create('safeSprite', 'my-mod/images/safe-sprite', 0, 0)
    end)
    if not ok then debug.error(message) end
end
```

### Solid Color Sprite Without A Flash

`makeSolidSprite` creates the graphic immediately. It does not run a camera flash.

```lua
function onCreate()
    makeSolidSprite('redPanel', 40, 40, 320, 120, '#D92B3A', 'hud', 100)
    setObjectAlpha('redPanel', 0.8)
end

function onDestroy()
    removeSprite('redPanel')
end
```

### Lua Note Type Behavior

Place the script in a loaded Lua script folder and filter the note payload by `kind`. This example makes a `Heal Note` restore health without adding any screen flash.

```lua
local healAmount = 0.08

function onNoteHit(event)
    if event.note == nil then return end
    if event.note.kind ~= 'Heal Note' then return end
    addHealth(healAmount)
end

function onNoteMiss(event)
    if event.note == nil then return end
    if event.note.kind ~= 'Heal Note' then return end
    addHealth(-0.12)
end
```

The note payload can contain `strumTime`, `direction`, `noteData`, and `kind`. Check for `nil` because ghost misses do not always contain a normal note.

### Read The Current Note Event

```lua
function onNoteIncoming(event)
    local current = getCurrentEvent()
    if current == nil or current.note == nil then return end

    debug.info('Incoming direction: ' .. tostring(current.note.direction))
    debug.info('Incoming kind: ' .. tostring(current.note.kind))
end
```

### Keyboard And Mouse Input

```lua
function onUpdate(elapsed)
    if keyJustPressed('F6') then
        setDebugDisplayVisible(not getDebugDisplayVisible())
    end

    if mouseJustPressed() then
        debug.print('Mouse: ' .. mouseX() .. ', ' .. mouseY())
    end
end
```

### Health, Score, Combo, And Accuracy

```lua
function onBeatHit(beat)
    if beat % 8 ~= 0 then return end

    local tallies = getTallies()
    debug.print('Health: ' .. tostring(getHealth()))
    debug.print('Score: ' .. tostring(getScore()))
    debug.print('Combo: ' .. tostring(getCombo()))
    debug.print('Accuracy: ' .. tostring(getAccuracy()))
    debug.print('Sicks: ' .. tostring(tallies.sick))
end
```

### Position And Animate A Strumline

```lua
function onCreate()
    setStrumlinePosition('player', 420, 80)
    setStrumlineAlpha('opponent', 0.9)
    setStrumlineVisible('player', true)
end

function onStepHit(step)
    if step % 16 == 0 then
        playStrumlineAnimation('player', 0, 'confirm')
    end
end
```

### Read Chart Notes And Events

```lua
function onSongLoaded()
    local notes = getChartNotes()
    local events = getChartEvents()
    debug.info('Chart notes: ' .. tostring(#notes))
    debug.info('Chart events: ' .. tostring(#events))
end
```

### Camera Controls

```lua
function onSongStart()
    cameraFlash('hud', '#FFFFFF', 0.25)
    cameraShake('game', 0.006, 0.2)
    tweenCameraZoom(1.08, 0.35, false, 'quadOut')
end

function onDestroy()
    cancelCameraTweens()
    resetCamera(true, true, true)
end
```

### JSON And Text Files

```lua
function onCreate()
    local data = {
        enabled = true,
        amount = 3,
        label = 'LuaSlice'
    }

    local encoded = jsonStringify(data, '  ')
    local ok = writeTextFile('mods/my-mod/lua-example.json', encoded)
    if not ok then return end

    local text = readTextFile('mods/my-mod/lua-example.json')
    local decoded = jsonParse(text)
    debug.print(decoded.label)
end
```

File paths are native filesystem paths. Keep writes inside your mod folder and check the returned value.

### Script Priority And Hook Control

```lua
function onCreate()
    script.setPriority(50)
end

function onUpdate(elapsed)
    if getHealth() <= 0.25 then
        script.disableHook('onUpdate')
        debug.warn('Low-health update hook stopped.')
    end
end
```

### Character And Stage Checks

```lua
function onCreate()
    if stage.exists('mainStage') then
        stage.change('mainStage')
    end

    if character.exists('player') then
        character.playAnim('player', 'idle', true)
    end
end
```

### Playback And Vocals

```lua
function onSongStart()
    setPlaybackRate(1.0)
    setScrollSpeed(1.15, 'both')
    setVocalsVolume(1.0, 1.0)
end

function onPause()
    pauseSound('ambience')
end

function onResume()
    resumeSound('ambience')
end
```

### Safe Shader Cleanup

```lua
function onCreate()
    if not shader.make('heat', 'my-mod/shaders/heat.frag') then return end
    setLuaCameraShader('heat', 'game')
end

function onDestroy()
    removeLuaCameraShader('game')
end
```

### Save A Mod Setting

```lua
function onCreate()
    local launches = save.get('launches', 0)
    save.set('launches', launches + 1)
    save.flush()
end
```

### Schedule Work Without Per-Frame Polling

```lua
function onCreate()
    timer.after(1.0, function()
        debug.info('One second passed.')
    end)

    timer.every(0.5, function()
        addHealth(0.01)
    end)
end
```

## Error Reports And Logger
- Lua errors are written to `logs/lua`.
- Error windows include the script path, hook or API, Lua line number when available, report path, suggestions, and a performance warning only when repeated errors could affect FPS or memory.
- `-DFEATURE_LOGGER` enables the live Lua logger and writes logger builds to `export/logger/<target>/bin`.
- `-DNO_LUA` disables Lua support. Lua is enabled by default on native C++ builds.

## Current Limits
- Native builds use LuaJIT 2.1 through hxluajit and hxluajit-wrapper. HTML5 does not use this native Lua runtime.
- Script folders, `.lua`/`.luag` extensions, callbacks and isolated/global behavior are unchanged. Use Lua 5.1-compatible source syntax: Lua 5.4 bytecode, variable attributes, floor-division syntax and native bitwise operators are not supported. `table.pack` and `table.unpack` are supplied for compatibility; use `bit` functions for bitwise operations.
