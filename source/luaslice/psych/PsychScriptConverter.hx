package luaslice.psych;

#if sys
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

class PsychScriptConverter
{
  static final MEDIA_FOLDERS:Array<String> = ['images', 'sounds', 'music', 'shaders', 'videos', 'fonts'];
  static final SCRIPT_FOLDERS:Array<String> = ['scripts', 'stages', 'characters', 'custom_events', 'custom_notetypes'];

  public static function convert(source:String, output:String, report:PsychReport):Void
  {
    var scripts = 0;
    for (folder in SCRIPT_FOLDERS) scripts += convertFolder(Path.join([source, folder]), Path.join([output, folder]));
    scripts += convertSongScripts(source, output);
    var settings = Path.join([source, 'data', 'settings.json']);
    if (FileSystem.exists(settings))
    {
      FileSystem.createDirectory(Path.join([output, 'data']));
      File.copy(settings, Path.join([output, 'data', 'settings.json']));
      report.info('Mod settings: data/settings.json copied.');
    }
    if (scripts > 0) report.info('Scripts: $scripts script files converted to .luap (Psych Lua). HScript (.hx) files run through the Psych HScript layer.');

    var copied = 0;
    for (folder in MEDIA_FOLDERS)
    {
      var from = Path.join([source, folder]);
      if (isDirectory(from)) copied += copyFolder(from, Path.join([output, folder]));
    }
    if (copied > 0) report.info('Media: $copied files from images, sounds, music, shaders, videos and fonts copied for scripts to use.');
  }

  static function convertSongScripts(source:String, output:String):Int
  {
    var data = Path.join([source, 'data']);
    if (!isDirectory(data)) return 0;
    var total = 0;
    for (name in FileSystem.readDirectory(data))
    {
      var folder = Path.join([data, name]);
      if (isDirectory(folder)) total += convertFolder(folder, Path.join([output, 'data', PsychSongConverter.songId(name)]));
    }
    return total;
  }

  static function convertFolder(from:String, to:String):Int
  {
    if (!isDirectory(from)) return 0;
    var total = 0;
    for (name in FileSystem.readDirectory(from))
    {
      var path = Path.join([from, name]);
      if (FileSystem.isDirectory(path)) continue;
      var extension = Path.extension(name).toLowerCase();
      if (extension == 'lua')
      {
        FileSystem.createDirectory(to);
        File.copy(path, Path.join([to, Path.withoutExtension(name) + '.luap']));
        total++;
      }
      else if (extension == 'hx')
      {
        FileSystem.createDirectory(to);
        File.saveContent(Path.join([to, Path.withoutExtension(name) + '-hscript.luap']), hscriptWrapper(File.getContent(path)));
        total++;
      }
    }
    return total;
  }

  static final HSCRIPT_CALLBACKS:Array<String> = [
    'onCreate', 'onCreatePost', 'onUpdate', 'onUpdatePost', 'onBeatHit', 'onStepHit', 'onSectionHit', 'onStartCountdown', 'onCountdownStarted',
    'onCountdownTick', 'onSongStart', 'onEndSong', 'onDestroy', 'onEvent', 'eventEarlyTrigger', 'goodNoteHit', 'opponentNoteHit', 'noteMiss',
    'noteMissPress', 'onSpawnNote', 'preUpdateScore', 'onUpdateScore', 'onGameOver', 'onGameOverStart', 'onGameOverConfirm', 'onPause', 'onResume',
    'onRecalculateRating', 'onMoveCamera', 'onKeyPress', 'onKeyRelease', 'onNextDialogue', 'onSkipDialogue', 'onSpawnNotePost', 'onEventPushed'
  ];

  static function hscriptWrapper(code:String):String
  {
    var defined:Array<String> = [];
    var pattern = ~/function\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(/g;
    var rest = code;
    while (pattern.match(rest))
    {
      defined.push(pattern.matched(1));
      rest = pattern.matchedRight();
    }

    var equals = '==';
    while (code.indexOf(']' + equals + ']') >= 0) equals += '=';

    var lines = ['local hxSource = [' + equals + '[', code, ']' + equals + ']', 'runHaxeCode(hxSource)'];
    for (callback in HSCRIPT_CALLBACKS)
    {
      if (defined.indexOf(callback) < 0) continue;
      lines.push('function $callback(...) return runHaxeFunction(\'$callback\', {...}) end');
    }
    return lines.join('\n') + '\n';
  }

  static function copyFolder(from:String, to:String):Int
  {
    var total = 0;
    FileSystem.createDirectory(to);
    for (name in FileSystem.readDirectory(from))
    {
      var path = Path.join([from, name]);
      if (FileSystem.isDirectory(path)) total += copyFolder(path, Path.join([to, name]));
      else
      {
        File.copy(path, Path.join([to, name]));
        total++;
      }
    }
    return total;
  }

  static function isDirectory(path:String):Bool
  {
    return FileSystem.exists(path) && FileSystem.isDirectory(path);
  }
}
#end
