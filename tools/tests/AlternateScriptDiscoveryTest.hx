import haxe.io.Path;
import luaslice.script.ScriptDiscovery;
import sys.FileSystem;
import sys.io.File;

class AlternateScriptDiscoveryTest
{
  static function write(root:String, relative:String):String
  {
    final path = Path.join([root, relative]);
    FileSystem.createDirectory(Path.directory(path));
    File.saveContent(path, '');
    return path;
  }

  static function expect(value:Bool, label:String):Void
  {
    if (!value) throw 'FAILED: ' + label;
  }

  static function main():Void
  {
    final fixture = '.work/alternate-discovery/' + Date.now().getTime() + '-' + Std.random(1000000);
    final low = fixture + '/low';
    final high = fixture + '/high';
    final off = write(fixture + '/disabled', 'global.nxg');
    final oldGlobal = write(high, 'global.ssg');
    final currentGlobal = write(high, 'scripts/global.ssg');
    final classAlias = write(high, 'MainMenuState.ss');
    final classScript = write(high, 'scripts/states/MainMenuState.ss');
    final unrelated = write(high, 'scripts/states/OtherState.ss');
    final globalNx = write(high, 'scripts/helpers/shared.nxg');
    final menu = ScriptDiscovery.alternateScripts([low, high], 'MainMenuState');
    expect(menu.contains(currentGlobal) && !menu.contains(oldGlobal), 'Global aliases load once with the scripts folder preferred');
    expect(menu.contains(classScript) && !menu.contains(classAlias), 'Class aliases load once with the canonical folder preferred');
    expect(menu.contains(globalNx) && !menu.contains(unrelated) && !menu.contains(off), 'Shared NxScript remains available without loading unrelated or disabled scripts');
    final oldSong = write(high, 'data/songs/tutorial/chart.ss');
    final currentSong = write(high, 'gameplay/songs/tutorial/chart.ss');
    final lowSong = write(low, 'gameplay/songs/tutorial/chart.ss');
    final legacyNx = write(high, 'scripts/tutorial.nx');
    final otherSong = write(high, 'gameplay/songs/other/other.ss');
    final gameplay = ScriptDiscovery.alternateScripts([low, high], 'PlayState', 'tutorial');
    expect(gameplay.contains(currentSong) && !gameplay.contains(oldSong) && !gameplay.contains(lowSong), 'Song layouts respect mod priority and canonical filenames');
    expect(gameplay.contains(legacyNx) && !gameplay.contains(otherSong), 'Legacy direct NxScript song files still work without loading other songs');
    Sys.println('ALTERNATE_SCRIPT_DISCOVERY_OK');
  }
}
