package luaslice.psych;

#if sys
import haxe.Json;
import luaslice.psych.PsychStageConverter.PsychStageUsers;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

class PsychConverter
{
  public static final VERSION:Int = 17;
  static final MARKER:String = '.psych-source.json';

  public static var reconvertNext:Bool = false;
  public static var found(default, null):Int = 0;
  public static var warnings(default, null):Array<String> = [];

  public static function run(root:String):Bool
  {
    var force = reconvertNext;
    reconvertNext = false;
    warnings = [];
    PsychMod.warnings = [];
    var changed = false;
    try
    {
      var names = PsychDetector.listPsychMods(root);
      var shared = PsychDetector.hasSharedContent(root);
      found = names.length + (shared ? 1 : 0);
      for (name in names)
        if (convert(root, name, Path.join([root, name]), false, force)) changed = true;
      if (shared && convert(root, PsychDetector.SHARED_NAME, root, true, force)) changed = true;
    }
    catch (error:Dynamic)
    {
      warn('Psych import failed: ' + Std.string(error));
    }
    return changed;
  }

  static function convert(root:String, name:String, source:String, sharedOnly:Bool, force:Bool):Bool
  {
    var output = Path.join([root, name + PsychDetector.GENERATED_SUFFIX]);
    var marker = Path.join([output, MARKER]);
    var fingerprint = PsychFingerprint.of(source, sharedOnly);

    if (FileSystem.exists(output))
    {
      if (!FileSystem.exists(marker))
      {
        warn('"$output" already exists and was not made by LuaSlice, so "$name" was not imported. Rename or remove that folder.');
        return false;
      }
      if (!force && readFingerprint(marker) == fingerprint)
      {
        for (text in readWarnings(marker)) PsychMod.warnings.push('[$name] ' + text);
        return false;
      }
      deleteRecursive(output);
    }

    FileSystem.createDirectory(output);
    var report = new PsychReport('Psych import report for "$name"');
    var pack = readPack(source, sharedOnly);
    report.info('Source: ' + source);
    report.info('');
    File.saveContent(marker, Json.stringify({fingerprint: '', converter: VERSION, source: name}));
    PsychInventory.describe(source, sharedOnly, report);
    var songs:Array<String> = [];
    try
    {
      var characters = PsychCharacterConverter.convert(source, output, report);
      var stages = PsychStageConverter.read(source);
      var users:Map<String, PsychStageUsers> = [];
      songs = PsychSongConverter.convert(source, output, report, characters, stages, users);
      PsychStageConverter.convert(source, output, report, stages, characters, users);
      PsychScriptConverter.convert(source, output, report);
      var placed = PsychWeekConverter.convert(source, output, report, makeId(name), songs);
      var rest = songs.filter(id -> !placed.contains(id));
      if (rest.length > 0) PsychSongConverter.writeLevel(output, makeId(name) + '-songs', packTitle(name, pack) + ' Songs', rest);
    }
    catch (error:Dynamic)
    {
      report.warn('Song conversion stopped early: ' + Std.string(error));
    }
    report.info('');
    report.info('Converted so far: songs, charts, characters, stages, weeks and scripts (phases a to f).');

    var notes:Array<String> = [];
    for (line in report.lines)
      if (StringTools.startsWith(line, 'WARNING: ')) notes.push(line.substr(9));

    File.saveContent(Path.join([output, polymod.PolymodConfig.modMetadataFile]), metadata(name, pack));
    copyIcon(source, output, sharedOnly);
    File.saveContent(marker, Json.stringify({fingerprint: fingerprint, converter: VERSION, source: name, warnings: notes}));

    for (text in notes)
    {
      warnings.push('[$name] ' + text);
      PsychMod.warnings.push('[$name] ' + text);
      trace('[PSYCH] [$name] ' + text);
    }
    trace('[PSYCH] Imported "$name" into "$output" (${report.warnings} warnings).');
    return true;
  }

  static function warn(text:String):Void
  {
    warnings.push(text);
    PsychMod.warnings.push(text);
    trace('[PSYCH] ' + text);
  }

  static function readWarnings(marker:String):Array<String>
  {
    try
    {
      var data:Dynamic = Json.parse(File.getContent(marker));
      var list:Array<Dynamic> = data.warnings;
      return list == null ? [] : [for (item in list) Std.string(item)];
    }
    catch (_:Dynamic)
    {
      return [];
    }
  }

  static function readFingerprint(marker:String):String
  {
    try
    {
      var data:Dynamic = Json.parse(File.getContent(marker));
      if (data.converter != VERSION) return '';
      return Std.string(data.fingerprint);
    }
    catch (_:Dynamic)
    {
      return '';
    }
  }

  static function readPack(source:String, sharedOnly:Bool):Dynamic
  {
    var path = Path.join([source, 'pack.json']);
    if (sharedOnly || !FileSystem.exists(path)) return {};
    try
    {
      return Json.parse(File.getContent(path));
    }
    catch (_:Dynamic)
    {
      return {};
    }
  }

  static function packTitle(name:String, pack:Dynamic):String
  {
    return Std.isOfType(pack.name, String) && pack.name != '' ? pack.name : name;
  }

  static function metadata(name:String, pack:Dynamic):String
  {
    var title:String = packTitle(name, pack);
    var description:String = Std.isOfType(pack.description, String) ? pack.description : '';
    var extra:Dynamic = {};
    var color = packColor(pack);
    if (color != null) Reflect.setField(extra, 'color', color);
    return Json.stringify({
      title: title + PsychDetector.GENERATED_SUFFIX,
      description: description == '' ? 'Imported from a Psych Engine mod by LuaSlice.' : description,
      homepage: '',
      id: makeId(name),
      contributors: [{name: 'LuaSlice Psych importer', role: 'Converter'}],
      api_version: '0.8.7',
      mod_version: '1.0.0',
      license: '',
      metadata: extra
    }, null, '    ') + '\n';
  }

  static function packColor(pack:Dynamic):Null<String>
  {
    var color:Dynamic = pack.color;
    if (!Std.isOfType(color, Array)) return null;
    var parts:Array<Dynamic> = color;
    if (parts.length < 3) return null;
    var values:Array<Int> = [];
    for (i in 0...3)
    {
      var value = Std.parseInt(Std.string(parts[i]));
      if (value == null) return null;
      values.push(Std.int(Math.max(0, Math.min(255, value))));
    }
    return values.join(',');
  }

  static function makeId(name:String):String
  {
    var id = ~/[^a-z0-9_-]+/g.replace(name.toLowerCase(), '-');
    id = ~/^-+|-+$/g.replace(id, '');
    if (id == '') id = 'mod';
    return 'psych-' + id + '-' + haxe.crypto.Sha256.encode(name).substr(0, 6);
  }

  static function copyIcon(source:String, output:String, sharedOnly:Bool):Void
  {
    var icon = Path.join([source, 'pack.png']);
    if (sharedOnly || !FileSystem.exists(icon)) return;
    File.copy(icon, Path.join([output, '_polymod_icon.png']));
  }

  static function deleteRecursive(path:String):Void
  {
    if (!FileSystem.isDirectory(path))
    {
      FileSystem.deleteFile(path);
      return;
    }
    for (name in FileSystem.readDirectory(path)) deleteRecursive(Path.join([path, name]));
    FileSystem.deleteDirectory(path);
  }
}
#end
