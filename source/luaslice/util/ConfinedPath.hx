package luaslice.util;

import haxe.io.Path;
import sys.FileSystem;

#if windows
@:cppFileCode('#include <windows.h>')
#end
class ConfinedPath
{
  public static function resolve(root:String, relative:String):Null<String>
  {
    if (root == null || relative == null || Path.isAbsolute(relative)) return null;
    try
    {
      if (!FileSystem.exists(root) || !FileSystem.isDirectory(root)) return null;
      final base = Path.removeTrailingSlashes(Path.normalize(FileSystem.fullPath(root)));
      if (base == '') return null;
      var candidate = Path.normalize(Path.join([base, relative]));
      if (!within(candidate, base)) return null;
      #if (windows && cpp)
      var component = candidate;
      while (component != base)
      {
        if (untyped __cpp__('([](::String path) { DWORD attrs = GetFileAttributesW(path.wchar_str()); return attrs != INVALID_FILE_ATTRIBUTES && (attrs & FILE_ATTRIBUTE_REPARSE_POINT) != 0; })({0})', component))
          return null;
        final parent = Path.directory(component);
        if (parent == component || parent == '') return null;
        component = parent;
      }
      #end
      final missing:Array<String> = [];
      while (!FileSystem.exists(candidate))
      {
        missing.unshift(Path.withoutDirectory(candidate));
        final parent = Path.directory(candidate);
        if (parent == candidate || parent == '') return null;
        candidate = parent;
      }
      if (missing.length > 0)
      {
        if (!FileSystem.isDirectory(candidate)) return null;
        if (FileSystem.readDirectory(candidate).contains(missing[0])) return null;
      }
      final resolvedParent = FileSystem.fullPath(candidate);
      if (resolvedParent == null) return null;
      final resolved = Path.normalize(Path.join([resolvedParent].concat(missing)));
      return within(resolved, base) ? resolved : null;
    }
    catch (_:Dynamic) return null;
  }

  static function within(path:String, root:String):Bool
  {
    #if windows
    path = path.toLowerCase();
    root = root.toLowerCase();
    #end
    return path == root || StringTools.startsWith(path, root + '/');
  }
}
