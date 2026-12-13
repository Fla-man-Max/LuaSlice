package luaslice.psych;

#if sys
import haxe.Json;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

class PsychWeekConverter
{
  static final DEFAULT_TITLE:String = 'ui/story-mode/levels/tutorial';
  static final DEFAULT_BACKGROUND:String = '#F9CF51';
  static final SLOT_X:Array<Float> = [170, 490, 810];
  static final SLOT_Y:Float = 70;
  static final SLOT_STEP:Float = 320;

  public static function convert(source:String, output:String, report:PsychReport, levelPrefix:String, convertedSongs:Array<String>):Array<String>
  {
    var placed:Array<String> = [];
    var folder = Path.join([source, 'weeks']);
    if (!FileSystem.exists(folder) || !FileSystem.isDirectory(folder)) return placed;
    var files = FileSystem.readDirectory(folder);
    files.sort(Reflect.compare);

    var order = weekOrder(source, files);
    var levelIds:Map<String, String> = [];
    for (file in files)
    {
      if (Path.extension(file).toLowerCase() != 'json') continue;
      var stem = Path.withoutExtension(file);
      try
      {
        var data:Dynamic = Json.parse(File.getContent(Path.join([folder, file])));
        if (songsOf(data, convertedSongs, null, stem).length > 0)
          levelIds.set(stem, levelPrefix + '-' + StringTools.lpad(Std.string(order.indexOf(stem) + 1), '0', 2) + '-' + slug(stem));
      }
      catch (_:Dynamic) {}
    }

    for (file in files)
    {
      if (Path.extension(file).toLowerCase() != 'json') continue;
      var stem = Path.withoutExtension(file);
      try
      {
        for (id in convertOne(source, output, report, levelPrefix, stem, Path.join([folder, file]), convertedSongs, levelIds)) placed.push(id);
      }
      catch (error:Dynamic)
      {
        report.warn('Week "$stem" could not be converted: ' + Std.string(error));
      }
    }
    return placed;
  }

  static function weekOrder(source:String, files:Array<String>):Array<String>
  {
    var stems:Array<String> = [];
    for (file in files)
      if (Path.extension(file).toLowerCase() == 'json') stems.push(Path.withoutExtension(file));

    var order:Array<String> = [];
    for (path in [Path.join([source, 'weeks', 'weekList.txt']), Path.join([source, 'data', 'weekList.txt'])])
    {
      if (!FileSystem.exists(path)) continue;
      for (line in File.getContent(path).split('\n'))
      {
        var name = StringTools.trim(line).toLowerCase();
        for (stem in stems)
          if (stem.toLowerCase() == name && !order.contains(stem)) order.push(stem);
      }
      break;
    }
    for (stem in stems)
      if (!order.contains(stem)) order.push(stem);
    return order;
  }

  static function songsOf(data:Dynamic, convertedSongs:Array<String>, report:Null<PsychReport>, stem:String):Array<String>
  {
    var songs:Array<String> = [];
    var entries:Array<Dynamic> = data.songs ?? [];
    for (entry in entries)
    {
      var list:Array<Dynamic> = entry;
      if (list == null || list.length == 0) continue;
      var id = PsychSongConverter.songId(Std.string(list[0]));
      if (convertedSongs.contains(id)) songs.push(id);
      else if (report != null)
        report.warn('Week "$stem": song "${list[0]}" was not found in data/, so it was left out.');
    }
    return songs;
  }

  static function convertOne(source:String, output:String, report:PsychReport, levelPrefix:String, stem:String, path:String, convertedSongs:Array<String>,
      levelIds:Map<String, String>):Array<String>
  {
    var data:Dynamic = Json.parse(File.getContent(path));
    var songs = songsOf(data, convertedSongs, report, stem);
    if (songs.length == 0)
    {
      report.warn('Week "$stem" has no songs that could be converted, so no level was made.');
      return [];
    }

    var levelId = levelIds.get(stem) ?? (levelPrefix + '-' + slug(stem));
    var folder = Path.join([output, 'ui', 'story-mode', 'levels']);
    FileSystem.createDirectory(folder);

    var titleAsset = DEFAULT_TITLE;
    var title = Path.join([source, 'images', 'storymenu', stem + '.png']);
    if (FileSystem.exists(title))
    {
      File.copy(title, Path.join([folder, levelId + '.png']));
      titleAsset = 'ui/story-mode/levels/' + levelId;
    }
    else
      report.info('Week "$stem": no title picture at images/storymenu/$stem.png, so the Tutorial title is used.');

    var name:String = Std.string(data.storyName ?? data.weekName ?? stem);
    var props = convertCharacters(source, output, report, stem, levelId, data.weekCharacters);
    var level:Dynamic = {
      version: '1.0.0',
      name: name,
      titleAsset: titleAsset,
      background: convertBackground(source, output, report, stem, levelId, data.weekBackground),
      visible: data.hideStoryMode != true,
      freeplay: data.hideFreeplay != true,
      songs: songs,
      props: props
    };
    var requirement = lockedBy(report, stem, levelId, data, levelIds);
    if (requirement != null) Reflect.setField(level, 'unlockedAfter', requirement);
    File.saveContent(Path.join([folder, levelId + '.json']), Json.stringify(level, null, '  ') + '\n');

    if (data.hiddenUntilUnlocked == true) report.info('Week "$stem": "hiddenUntilUnlocked" is not supported, so the locked week is shown with a lock.');
    report.info('Week "$stem" -> level "$levelId" (${songs.length} songs, ${props.length} menu characters).');
    return songs;
  }

  static function lockedBy(report:PsychReport, stem:String, levelId:String, data:Dynamic, levelIds:Map<String, String>):Null<String>
  {
    if (data.startUnlocked != false) return null;
    var before:String = Std.isOfType(data.weekBefore, String) ? data.weekBefore : '';
    var id = before == '' ? null : levelIds.get(before);
    if (id == null || id == levelId)
    {
      report.warn('Week "$stem" starts locked in Psych, but the week before it ("$before") is not in this mod, so it starts unlocked.');
      return null;
    }
    report.info('Week "$stem" unlocks after "$before" is finished.');
    return id;
  }

  static function convertBackground(source:String, output:String, report:PsychReport, stem:String, levelId:String, name:Dynamic):String
  {
    var key:String = Std.isOfType(name, String) ? StringTools.trim(name) : '';
    if (key == '') return DEFAULT_BACKGROUND;
    var path = Path.join([source, 'images', 'menubackgrounds', 'menu_' + key + '.png']);
    if (!FileSystem.exists(path))
    {
      report.warn('Week "$stem": the background picture images/menubackgrounds/menu_$key.png was not found, so the yellow background is used.');
      return DEFAULT_BACKGROUND;
    }
    var folder = Path.join([output, 'ui', 'story-mode', 'backgrounds']);
    FileSystem.createDirectory(folder);
    File.copy(path, Path.join([folder, levelId + '.png']));
    return 'ui/story-mode/backgrounds/' + levelId;
  }

  static function convertCharacters(source:String, output:String, report:PsychReport, stem:String, levelId:String, characters:Dynamic):Array<Dynamic>
  {
    var props:Array<Dynamic> = [];
    var names:Array<Dynamic> = Std.isOfType(characters, Array) ? characters : [];
    for (slot in 0...3)
    {
      var name:String = slot < names.length && names[slot] != null ? Std.string(names[slot]) : '';
      if (name == '') continue;
      var prop = convertCharacter(source, output, report, stem, levelId, name, slot, props.length);
      if (prop != null) props.push(prop);
    }
    return props;
  }

  static function convertCharacter(source:String, output:String, report:PsychReport, stem:String, levelId:String, name:String, slot:Int,
      index:Int):Null<Dynamic>
  {
    var folder = Path.join([source, 'images', 'menucharacters']);
    var jsonPath = Path.join([folder, name + '.json']);
    if (!FileSystem.exists(jsonPath))
    {
      report.warn('Week "$stem": the menu character "$name" has no images/menucharacters/$name.json, so it was left out.');
      return null;
    }

    var data:Dynamic = Json.parse(File.getContent(jsonPath));
    var image:String = Std.string(data.image ?? name);
    var png = Path.join([folder, image + '.png']);
    var xml = Path.join([folder, image + '.xml']);
    if (!FileSystem.exists(png) || !FileSystem.exists(xml))
    {
      report.warn('Week "$stem": the menu character "$name" needs images/menucharacters/$image.png and $image.xml, so it was left out.');
      return null;
    }

    var idle:String = Std.string(data.idle_anim ?? '');
    if (idle == '')
    {
      report.warn('Week "$stem": the menu character "$name" has no idle_anim, so it was left out.');
      return null;
    }

    var assetName = levelId + '-' + slug(name);
    var propFolder = Path.join([output, 'ui', 'story-mode', 'props']);
    FileSystem.createDirectory(propFolder);
    File.copy(png, Path.join([propFolder, assetName + '.png']));
    File.copy(xml, Path.join([propFolder, assetName + '.xml']));

    var position:Array<Dynamic> = Std.isOfType(data.position, Array) ? data.position : [];
    var shiftX:Float = position.length > 0 ? Std.parseFloat(Std.string(position[0])) : 0;
    var shiftY:Float = position.length > 1 ? Std.parseFloat(Std.string(position[1])) : 0;
    if (Math.isNaN(shiftX)) shiftX = 0;
    if (Math.isNaN(shiftY)) shiftY = 0;

    var animations:Array<Dynamic> = [{name: 'idle', prefix: idle, frameRate: 24, looped: true}];
    var confirm:String = Std.string(data.confirm_anim ?? '');
    if (confirm != '' && confirm != idle) animations.push({name: 'confirm', prefix: confirm, frameRate: 24, looped: false});

    if (data.antialiasing == false) report.info('Week "$stem": the menu character "$name" turns off smoothing in Psych, which the story menu cannot do, so it is smoothed.');

    return {
      assetPath: 'ui/story-mode/props/' + assetName,
      scale: data.scale != null ? data.scale : 1.0,
      offsets: [SLOT_X[slot] - shiftX - SLOT_STEP * index, SLOT_Y - shiftY],
      flipX: data.flipX == true,
      danceEvery: 0,
      startingAnimation: 'idle',
      animations: animations
    };
  }

  static function slug(text:String):String
  {
    var id = ~/[^a-z0-9_-]+/g.replace(text.toLowerCase(), '-');
    return ~/^-+|-+$/g.replace(id, '');
  }
}
#end
