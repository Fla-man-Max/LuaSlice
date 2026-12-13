import haxe.io.Path;
import luaslice.script.ScriptDiscovery;
import sys.FileSystem;
import sys.io.File;

class ScriptDiscoveryTest
{
  static var checks:Int = 0;

  static function expect(value:Bool, label:String):Void
  {
    if (!value) throw 'FAILED: ' + label;
    checks++;
    Sys.println('PASS: ' + label);
  }

  static function write(root:String, relative:String):String
  {
    final path = Path.join([root, relative]);
    FileSystem.createDirectory(Path.directory(path));
    File.saveContent(path, '');
    return path;
  }

  static function main():Void
  {
    expect(luaslice.lua.LuaHookCatalog.ALL.contains('onCreatePost'), 'Post-create hook is captured for discovered Lua scripts');
    final fixture = '.work/script-discovery/' + Date.now().getTime() + '-' + Std.random(1000000);
    final root = fixture + '/mods';
    final low = root + '/low';
    final high = root + '/high';
    final disabled = root + '/disabled';
    FileSystem.createDirectory(root);
    final loose = write(root, 'global.luag');
    final isolatedGlobal = write(root, 'global.lua');
    final helper = write(high, 'scripts/luag/helpers.luag');
    final isolated = write(high, 'scripts/menu/isolated.lua');
    final classScript = write(high, 'scripts/states/MainMenuState.lua');
    final off = write(disabled, 'global.luag');
    final song = write(high, 'scripts/tutorial.luag');
    final state = ScriptDiscovery.luaStateScripts([root, low, high], 'MainMenuState', ['tutorial'], fixture + '/engine');
    expect(state.contains(loose), 'Loose global .luag loads outside gameplay');
    expect(state.contains(helper), 'Shared helper folder loads outside gameplay');
    expect(state.contains(isolated), 'Menu-scoped isolated .lua is discovered');
    expect(state.contains(classScript), 'Class-scoped isolated .lua is discovered');
    expect(!state.contains(off), 'Disabled mod scripts are excluded');
    expect(!state.contains(song), 'Song-specific shared script does not run in menus');
    expect(!state.contains(isolatedGlobal), 'Legacy isolated gameplay global does not unexpectedly run in menus');
    expect(state.length == 4, 'Each physical menu script loads once');
    final looseClass = write(root, 'scripts/states/MainMenuState.lua');
    final lowClass = write(low, 'scripts/states/MainMenuState.lua');
    final highClassAlias = write(high, 'MainMenuState.lua');
    final lowMenu = write(low, 'scripts/menu/setup.lua');
    final highMenu = write(high, 'scripts/menu/setup.lua');
    final independentState = ScriptDiscovery.luaStateScripts([root, low, high], 'MainMenuState', ['tutorial'], fixture + '/engine');
    expect(independentState.contains(looseClass) && independentState.contains(lowClass) && independentState.contains(classScript),
      'Loose and independent enabled mods each keep their class entrypoint');
    expect(!independentState.contains(highClassAlias), 'Class path aliases execute once inside the same mod');
    expect(independentState.contains(lowMenu) && independentState.contains(highMenu), 'Independent menu scripts do not displace each other by filename');
    final lowCanonical = write(low, 'scripts/global.luag');
    final highLegacy = write(high, 'global.luag');
    final highCanonical = write(high, 'scripts/global.luag');
    final mixed = ScriptDiscovery.luaStateScripts([root, low, high], 'MainMenuState', ['tutorial'], fixture + '/engine');
    expect(mixed.contains(highCanonical), 'Highest-priority canonical global script wins');
    expect(mixed.contains(lowCanonical) && mixed.contains(loose), 'Independent mods each keep their global entrypoint');
    expect(!mixed.contains(highLegacy), 'Same-mod legacy alias does not execute alongside its canonical entrypoint');
    final oldSong = write(high, 'data/songs/tutorial/knightscript.lua');
    final newSong = write(high, 'gameplay/songs/tutorial/knightscript.lua');
    final lowerSong = write(low, 'gameplay/songs/tutorial/knightscript.lua');
    final otherSong = write(high, 'gameplay/songs/other/other.lua');
    final playState = write(high, 'scripts/states/PlayState.lua');
    final gameplay = ScriptDiscovery.luaGameplayScripts([root, low, high], 'tutorial', ['tutorial', 'other'], fixture + '/engine');
    expect(gameplay.contains(newSong), 'Gameplay finds the current song in the Preview 4 folder');
    expect(!gameplay.contains(oldSong) && !gameplay.contains(lowerSong), 'Song aliases obey mod priority and canonical path preference');
    expect(gameplay.contains(playState), 'Gameplay owns the PlayState class script');
    expect(gameplay.contains(song), 'The selected song direct script loads during gameplay');
    expect(!gameplay.contains(otherSong) && !gameplay.contains(classScript) && !gameplay.contains(isolated), 'Other songs and menu-only scripts do not run during gameplay');
    expect(gameplay.filter(path -> path == highCanonical).length == 1, 'Shared global loads once in the gameplay manager');
    final oldStage = write(high, 'stages/stage.lua');
    final stage = write(high, 'gameplay/stages/stage/stage.lua');
    final character = write(high, 'characters/bf.lua');
    final unrelatedCharacter = write(high, 'characters/pico.lua');
    final entities = ScriptDiscovery.luaGameplayScripts([root, low, high], 'tutorial', ['tutorial', 'other'], fixture + '/engine', 'stage', ['bf', 'bf']);
    expect(entities.contains(stage) && !entities.contains(oldStage), 'Stage scripts use canonical paths without loading a legacy alias twice');
    expect(entities.filter(path -> path == character).length == 1, 'Only active character scripts load, once per character ID');
    expect(!entities.contains(unrelatedCharacter), 'Other character scripts do not run in the current song');
    final pause = write(high, 'scripts/pause/buttons.lua');
    final gameplayTool = write(high, 'scripts/gameplay/tools/helper.luag');
    final directStage = write(high, 'scripts/stage-second.lua');
    final scoped = ScriptDiscovery.luaGameplayScripts([root, low, high], 'tutorial', ['tutorial'], fixture + '/engine', 'second', ['bf']);
    expect(scoped.contains(pause) && scoped.contains(gameplayTool), 'Gameplay preserves pause and nested gameplay script folders');
    expect(scoped.contains(directStage), 'Legacy stage-prefixed script remains discoverable');
    final menuOnly = ScriptDiscovery.luaStateScripts([root, low, high], 'MainMenuState', ['tutorial'], fixture + '/engine');
    expect(!menuOnly.contains(pause) && !menuOnly.contains(gameplayTool) && !menuOnly.contains(directStage), 'Gameplay folders and stage-prefixed scripts remain out of menus');
    final directCharacter = write(high, 'scripts/character-unrelated.lua');
    final sharedCharacter = write(high, 'scripts/character-unrelated.luag');
    final canonicalCharacter = write(high, 'gameplay/characters/bf/bf.lua');
    final activeAlias = write(high, 'scripts/character-bf.lua');
    final scopedCharacters = ScriptDiscovery.luaGameplayScripts([root, low, high], 'tutorial', ['tutorial'], fixture + '/engine', 'stage', ['bf']);
    expect(!scopedCharacters.contains(directCharacter) && !scopedCharacters.contains(sharedCharacter), 'Prefixed scripts for unrelated characters do not run in songs');
    expect(scopedCharacters.contains(canonicalCharacter) && !scopedCharacters.contains(activeAlias), 'Character prefix alias does not duplicate a canonical script');
    final characterMenu = ScriptDiscovery.luaStateScripts([root, low, high], 'MainMenuState', ['tutorial'], fixture + '/engine');
    expect(!characterMenu.contains(sharedCharacter), 'Shared character-prefixed scripts do not run in menus');
    final scriptsMod = root + '/scripts';
    final registeredGlobal = write(scriptsMod, 'global.lua');
    final registered = ScriptDiscovery.luaGameplayScripts([root, scriptsMod, high], 'tutorial', ['tutorial'], fixture + '/engine');
    expect(registered.contains(isolatedGlobal) && registered.contains(registeredGlobal), 'An active mod named scripts does not replace the loose global.lua entrypoint');
    write(scriptsMod, '_polymod_meta.json');
    final disabledScriptsMod = ScriptDiscovery.luaGameplayScripts([root, high], 'tutorial', ['tutorial'], fixture + '/engine');
    expect(disabledScriptsMod.contains(isolatedGlobal) && !disabledScriptsMod.contains(registeredGlobal), 'A disabled mod named scripts is not scanned as a loose script folder');
    final disabledMenu = write(scriptsMod, 'menu/disabled.lua');
    final disabledClass = write(scriptsMod, 'states/MainMenuState.lua');
    final protectedMenu = ScriptDiscovery.luaStateScripts([root, high], 'MainMenuState', ['tutorial'], fixture + '/engine');
    expect(!protectedMenu.contains(disabledMenu) && !protectedMenu.contains(disabledClass), 'Disabled scripts-mod menu and class files stay out of loose discovery');
    Sys.println('SCRIPT_DISCOVERY_OK: ' + checks + ' checks');
  }
}
