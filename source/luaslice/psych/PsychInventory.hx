package luaslice.psych;

#if sys
import haxe.io.Path;
import sys.FileSystem;

class PsychInventory
{
  public static function describe(source:String, sharedOnly:Bool, report:PsychReport):Void
  {
    var weeks = count(source, 'weeks', ['json']);
    var characters = count(source, 'characters', ['json']);
    var stages = count(source, 'stages', ['json']);
    var charts = countChartFolders(source);
    var songs = countSongFolders(source);
    var events = count(source, 'custom_events', ['lua', 'txt', 'hx']);
    var noteTypes = count(source, 'custom_notetypes', ['lua', 'txt', 'hx']);
    var shaders = count(source, 'shaders', ['frag', 'vert']);
    var videos = count(source, 'videos', ['mp4', 'webm', 'mov']);
    var fonts = count(source, 'fonts', ['ttf', 'otf']);
    var images = count(source, 'images', ['png']);
    var lua = countAll(source, sharedOnly, ['lua']);
    var hscript = countAll(source, sharedOnly, ['hx']);

    report.info('Found in the original mod:');
    report.info('  weeks: $weeks, characters: $characters, stages: $stages');
    report.info('  songs with a chart folder: $charts, songs with audio: $songs');
    report.info('  custom events: $events, custom note types: $noteTypes');
    report.info('  Lua scripts: $lua, HScript scripts: $hscript');
    report.info('  images: $images, shaders: $shaders, videos: $videos, fonts: $fonts');
    report.info('');
    if (hscript > 0)
    {
      var names = listAll(source, sharedOnly, ['hx']);
      var shown = names.slice(0, 8).join(', ');
      var more = names.length > 8 ? ' and ${names.length - 8} more' : '';
      report.warn('$hscript HScript (.hx) files were converted to run through the Psych HScript layer. Parts that use Psych classes LuaSlice does not have will not work: $shown$more.');
    }
  }

  static function listAll(source:String, sharedOnly:Bool, extensions:Array<String>):Array<String>
  {
    var found:Array<String> = [];
    if (!sharedOnly) collect(source, source, extensions, found);
    else
      for (folder in PsychDetector.SHARED_FOLDERS) collect(Path.join([source, folder]), source, extensions, found);
    return found;
  }

  static function collect(directory:String, root:String, extensions:Array<String>, found:Array<String>):Void
  {
    if (!FileSystem.exists(directory) || !FileSystem.isDirectory(directory)) return;
    for (name in FileSystem.readDirectory(directory))
    {
      var path = Path.join([directory, name]);
      if (FileSystem.isDirectory(path)) collect(path, root, extensions, found);
      else if (extensions.contains(Path.extension(name).toLowerCase())) found.push(path.substr(root.length + 1).split('\\').join('/'));
    }
  }

  static function count(source:String, folder:String, extensions:Array<String>):Int
  {
    return countIn(Path.join([source, folder]), extensions);
  }

  static function countAll(source:String, sharedOnly:Bool, extensions:Array<String>):Int
  {
    if (!sharedOnly) return countIn(source, extensions);
    var total = 0;
    for (folder in PsychDetector.SHARED_FOLDERS) total += count(source, folder, extensions);
    return total;
  }

  static function countIn(directory:String, extensions:Array<String>):Int
  {
    if (!FileSystem.exists(directory) || !FileSystem.isDirectory(directory)) return 0;
    var total = 0;
    for (name in FileSystem.readDirectory(directory))
    {
      var path = Path.join([directory, name]);
      if (FileSystem.isDirectory(path)) total += countIn(path, extensions);
      else if (extensions.contains(Path.extension(name).toLowerCase())) total++;
    }
    return total;
  }

  static function countChartFolders(source:String):Int
  {
    var data = Path.join([source, 'data']);
    if (!FileSystem.exists(data) || !FileSystem.isDirectory(data)) return 0;
    var total = 0;
    for (name in FileSystem.readDirectory(data))
    {
      var path = Path.join([data, name]);
      if (FileSystem.isDirectory(path) && countIn(path, ['json']) > 0) total++;
    }
    return total;
  }

  static function countSongFolders(source:String):Int
  {
    var songs = Path.join([source, 'songs']);
    if (!FileSystem.exists(songs) || !FileSystem.isDirectory(songs)) return 0;
    var total = 0;
    for (name in FileSystem.readDirectory(songs))
    {
      var path = Path.join([songs, name]);
      if (FileSystem.isDirectory(path) && countIn(path, ['ogg', 'mp3', 'wav']) > 0) total++;
    }
    return total;
  }
}
#end
