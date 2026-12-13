package luaslice.psych;

#if sys
import haxe.io.Path;
import sys.FileSystem;

class PsychDetector
{
  public static final SHARED_FOLDERS:Array<String> = [
    'characters', 'custom_events', 'custom_notetypes', 'data', 'songs', 'music', 'sounds', 'shaders', 'videos', 'images', 'stages', 'weeks', 'fonts',
    'scripts', 'achievements'
  ];

  public static final GENERATED_SUFFIX:String = ' (Psych)';
  public static final SHARED_NAME:String = 'Psych Shared';

  static final PSYCH_ONLY_FOLDERS:Array<String> = ['weeks', 'custom_events', 'custom_notetypes'];
  static final PSYCH_JSON_FOLDERS:Array<String> = ['characters', 'stages'];

  public static function isShared(dir:String):Bool
  {
    return SHARED_FOLDERS.contains(dir.toLowerCase());
  }

  public static function isGenerated(dir:String):Bool
  {
    return StringTools.endsWith(dir, GENERATED_SUFFIX);
  }

  public static function hasMetadata(path:String):Bool
  {
    return FileSystem.exists(Path.join([path, polymod.PolymodConfig.modMetadataFile]));
  }

  public static function looksLikePsych(path:String):Bool
  {
    if (FileSystem.exists(Path.join([path, 'pack.json']))) return true;
    for (folder in PSYCH_ONLY_FOLDERS)
      if (isDirectory(Path.join([path, folder]))) return true;
    for (folder in PSYCH_JSON_FOLDERS)
      if (hasJson(Path.join([path, folder]))) return true;
    return false;
  }

  public static function isPsychMod(root:String, dir:String):Bool
  {
    if (dir == '' || dir.charAt(0) == '.' || isShared(dir) || isGenerated(dir)) return false;
    var path = Path.join([root, dir]);
    return isDirectory(path) && !hasMetadata(path) && looksLikePsych(path);
  }

  public static function skipsRepair(root:String, dir:String):Bool
  {
    return isShared(dir) || isPsychMod(root, dir);
  }

  public static function listPsychMods(root:String):Array<String>
  {
    var result:Array<String> = [];
    if (!isDirectory(root)) return result;
    for (dir in FileSystem.readDirectory(root))
      if (isPsychMod(root, dir)) result.push(dir);
    result.sort(Reflect.compare);
    return result;
  }

  public static function hasSharedContent(root:String):Bool
  {
    return isDirectory(root) && looksLikePsych(root);
  }

  static function isDirectory(path:String):Bool
  {
    return FileSystem.exists(path) && FileSystem.isDirectory(path);
  }

  static function hasJson(path:String):Bool
  {
    if (!isDirectory(path)) return false;
    for (file in FileSystem.readDirectory(path))
      if (StringTools.endsWith(file.toLowerCase(), '.json')) return true;
    return false;
  }
}
#end
