import luaslice.util.ConfinedPath;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

class ConfinedPathTest
{
  static var checks = 0;

  static function expect(actual:Null<String>, expected:Null<String>, name:String):Void
  {
    if (actual != expected) throw name + ': expected ' + expected + ', got ' + actual;
    checks++;
  }

  static function main():Void
  {
    final fixture = '.work/confined-path/' + Date.now().getTime() + '-' + Std.random(1000000);
    FileSystem.createDirectory(fixture + '/game/inside');
    FileSystem.createDirectory(fixture + '/game-neighbor');
    File.saveContent(fixture + '/game/existing.json', '{}');
    final root = Path.normalize(FileSystem.fullPath(fixture + '/game'));
    final sibling = Path.normalize(FileSystem.fullPath(fixture + '/game-neighbor'));
    expect(ConfinedPath.resolve(root, 'new.json'), root + '/new.json', 'new file in game folder');
    expect(ConfinedPath.resolve(root, 'inside/new.json'), root + '/inside/new.json', 'new file in existing subfolder');
    expect(ConfinedPath.resolve(root, 'new/folder/new.json'), root + '/new/folder/new.json', 'new subfolders');
    expect(ConfinedPath.resolve(root, 'existing.json'), root + '/existing.json', 'existing file');
    expect(ConfinedPath.resolve(root, '../game-neighbor/new.json'), null, 'sibling prefix is outside root');
    expect(ConfinedPath.resolve(root, 'existing.json/child'), null, 'file cannot become a parent directory');
    if (Sys.systemName() == 'Linux')
    {
      if (Sys.command('ln', ['-s', sibling, root + '/outside']) != 0) throw 'Could not create outside-link fixture';
      if (Sys.command('ln', ['-s', root + '/inside', root + '/alias']) != 0) throw 'Could not create inside-link fixture';
      if (Sys.command('ln', ['-s', sibling + '/missing', root + '/broken']) != 0) throw 'Could not create broken-link fixture';
      expect(ConfinedPath.resolve(root, 'outside/new.json'), null, 'existing symlink cannot escape root');
      expect(ConfinedPath.resolve(root, 'alias/new.json'), root + '/inside/new.json', 'internal symlink stays in root');
      expect(ConfinedPath.resolve(root, 'broken/new.json'), null, 'dangling link is not a new directory');
    }
    Sys.println('CONFINED_PATH_OK: ' + checks + ' checks');
  }
}
