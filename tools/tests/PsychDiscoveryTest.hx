import haxe.io.Path;
import luaslice.script.ScriptDiscovery;
import sys.FileSystem;
import sys.io.File;

class PsychDiscoveryTest
{
  static var checks = 0;

  static function expect(value:Bool, label:String):Void
  {
    if (!value) throw 'FAILED: ' + label;
    checks++;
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
    final root = '.work/psych-discovery/' + Date.now().getTime() + '-' + Std.random(1000000);
    final low = root + '/low';
    final high = root + '/high';
    final global = write(high, 'global.luapg');
    final script = write(high, 'scripts/common.luap');
    final lower = write(low, 'gameplay/songs/tutorial/knightscript.luap');
    final old = write(high, 'data/songs/tutorial/knightscript.luap');
    final current = write(high, 'gameplay/songs/tutorial/knightscript.luap');
    final actor = write(high, 'gameplay/characters/bf/bf.luap');
    final stage = write(high, 'gameplay/stages/mainStage/mainStage.luap');
    final event = write(high, 'custom_events/Test Event.luap');
    final kind = write(high, 'custom_notetypes/ItemNotePixel.luap');
    final original = write(high, 'scripts/original.lua');
    final offSong = write(high, 'gameplay/songs/other/other.luap');
    final offKind = write(high, 'custom_notetypes/Unused.luap');
    final offMod = write(root + '/disabled', 'scripts/disabled.luap');
    var entries = ScriptDiscovery.psychGameplayScripts([low, high], 'tutorial', 'mainStage', ['bf'], ['ItemNotePixel'], ['Test Event']);
    var paths = [for (entry in entries) entry.path];
    expect(paths.contains(current) && !paths.contains(old) && !paths.contains(lower), 'Song scripts respect mod priority and canonical folder precedence');
    expect(paths.contains(global) && paths.contains(script), 'Mod-wide scripts are discovered');
    expect(paths.contains(actor) && paths.contains(stage), 'Preview 4 character and stage scripts are discovered');
    expect(paths.contains(event) && paths.contains(kind), 'Only chart-referenced event and note scripts are discovered');
    expect(!paths.contains(original), 'Psych discovery does not consume original Lua extensions');
    expect(!paths.contains(offSong) && !paths.contains(offKind) && !paths.contains(offMod), 'Unrelated songs, note types and disabled mods stay excluded');
    expect(entries.length == 7, 'Each logical script loads once');
    expect(entries.filter(entry -> entry.root == high).length == 7, 'Every script retains its actual owning mod');
    final cased = write(high, 'data/Case-Song/script.luap');
    entries = ScriptDiscovery.psychGameplayScripts([high], 'case-song', '', [], [], []);
    expect(entries.filter(entry -> entry.path.toLowerCase() == cased.toLowerCase() && FileSystem.exists(entry.path)).length == 1,
      'Legacy Psych song-folder matching stays case-insensitive');
    final external = write(root, 'outside.luap');
    entries = ScriptDiscovery.psychGameplayScripts([high], '../../outside', '../bad', ['../outside'], ['../../outside'], ['../../outside']);
    expect(![for (entry in entries) entry.path].contains(external), 'Chart resource IDs cannot escape the owning mod');
    Sys.println('PSYCH_DISCOVERY_OK: ' + checks + ' checks');
  }
}
