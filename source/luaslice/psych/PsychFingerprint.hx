package luaslice.psych;

#if sys
import haxe.crypto.Sha256;
import haxe.io.Path;
import sys.FileSystem;

class PsychFingerprint
{
  public static function of(root:String, sharedOnly:Bool):String
  {
    var parts:Array<String> = [];
    walk(root, '', sharedOnly, parts);
    parts.sort(Reflect.compare);
    return Sha256.encode(parts.join('\n'));
  }

  static function walk(root:String, relative:String, sharedOnly:Bool, parts:Array<String>):Void
  {
    var directory = relative == '' ? root : Path.join([root, relative]);
    for (name in FileSystem.readDirectory(directory))
    {
      if (relative == '' && sharedOnly && !PsychDetector.isShared(name)) continue;
      var childRelative = relative == '' ? name : relative + '/' + name;
      var full = Path.join([root, childRelative]);
      if (FileSystem.isDirectory(full)) walk(root, childRelative, sharedOnly, parts);
      else
      {
        var info = FileSystem.stat(full);
        parts.push(childRelative + '|' + info.size + '|' + info.mtime.getTime());
      }
    }
  }
}
#end
