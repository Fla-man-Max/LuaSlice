package luaslice.psych;

#if sys
import haxe.Json;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

typedef PsychCharacterInfo =
{
  var vocalsFile:String;
  var originX:Float;
  var originY:Float;
}

private typedef PsychAtlas =
{
  var base:String;
  var kind:String;
  var names:Array<String>;
  var first:Map<String, {w:Float, h:Float}>;
}

class PsychCharacterConverter
{
  public static function convert(source:String, output:String, report:PsychReport):Map<String, PsychCharacterInfo>
  {
    var converted:Map<String, PsychCharacterInfo> = [];
    var folder = Path.join([source, 'characters']);
    if (!isDirectory(folder)) return converted;
    var files = FileSystem.readDirectory(folder);
    files.sort(Reflect.compare);
    for (file in files)
    {
      if (Path.extension(file).toLowerCase() != 'json') continue;
      var id = Path.withoutExtension(file);
      try
      {
        var info = convertOne(source, output, id, Path.join([folder, file]), report);
        if (info != null) converted.set(id, info);
      }
      catch (error:Dynamic)
      {
        report.warn('Character "$id" could not be converted: ' + Std.string(error));
      }
    }
    return converted;
  }

  static function convertOne(source:String, output:String, id:String, path:String, report:PsychReport):Null<PsychCharacterInfo>
  {
    var data:Dynamic = Json.parse(File.getContent(path));
    var images:Array<String> = [for (part in Std.string(data.image ?? '').split(',')) StringTools.trim(part)];
    images = images.filter(image -> image != '');
    if (images.length == 0)
    {
      report.warn('Character "$id" has no image.');
      return null;
    }

    var target = Path.join([output, 'gameplay', 'characters', id]);
    FileSystem.createDirectory(target);
    var scale:Float = data.scale ?? 1.0;
    var atlases:Array<PsychAtlas> = [];
    for (image in images)
    {
      var atlas = copyAtlas(source, target, image, report, id);
      if (atlas != null) atlases.push(atlas);
    }
    if (atlases.length == 0)
    {
      report.warn('Character "$id": none of its images were found (${images.join(', ')}).');
      return null;
    }

    var main = atlases[0];
    var animations:Array<Dynamic> = [];
    var animList:Array<Dynamic> = data.animations ?? [];
    var origin:Null<{x:Float, y:Float}> = null;
    for (anim in animList)
    {
      var prefix:String = Std.string(anim.name);
      var entry:Dynamic = {name: Std.string(anim.anim), prefix: prefix};
      var atlas = findAtlas(atlases, prefix);
      if (atlas != main && atlas != null) entry.assetPath = 'gameplay/characters/$id/' + atlas.base;
      if (anim.fps != null) entry.frameRate = anim.fps;
      if (anim.loop == true) entry.looped = true;
      var indices:Array<Dynamic> = anim.indices ?? [];
      if (indices.length > 0) entry.frameIndices = indices;
      var offsets:Array<Dynamic> = anim.offsets ?? [];
      if (offsets.length >= 2) entry.offsets = [offsets[0], offsets[1]];
      animations.push(entry);
      if (origin == null && atlas != null && atlas.first.exists(prefix))
      {
        var size = atlas.first.get(prefix);
        origin = {x: size.w / 2 * scale, y: size.h * scale};
      }
    }
    if (origin == null)
    {
      origin = {x: 0, y: 0};
      report.warn('Character "$id": the sprite size could not be read, so its position may be off.');
    }

    var position:Array<Dynamic> = data.position ?? [0, 0];
    var camera:Array<Dynamic> = data.camera_position ?? [0, 0];
    var iconName:String = Std.string(data.healthicon ?? id);
    var result:Dynamic = {
      version: '1.0.0',
      name: id,
      assetPath: 'gameplay/characters/$id/' + main.base,
      renderType: main.kind,
      scale: scale,
      offsets: [num(position, 0), num(position, 1)],
      cameraOffsets: [num(camera, 0), num(camera, 1)],
      singTime: data.sing_duration ?? 4,
      flipX: data.flip_x == true,
      healthIcon: {id: id},
      animations: animations
    };
    var colors:Array<Dynamic> = data.healthbar_colors ?? [];
    if (colors.length >= 3) result.healthBarColor = [Std.int(colors[0]), Std.int(colors[1]), Std.int(colors[2])];
    if (data.no_antialiasing == true) result.isPixel = true;
    File.saveContent(Path.join([target, '$id.json']), Json.stringify(result, null, '  ') + '\n');

    copyIcon(source, target, id, iconName, report);
    report.info('Character "$id" converted (${animations.length} animations).');
    return {vocalsFile: Std.string(data.vocals_file ?? ''), originX: origin.x, originY: origin.y};
  }

  static function num(values:Array<Dynamic>, index:Int):Float
  {
    return values.length > index ? Std.parseFloat(Std.string(values[index])) : 0;
  }

  static function findAtlas(atlases:Array<PsychAtlas>, prefix:String):Null<PsychAtlas>
  {
    for (atlas in atlases)
      for (name in atlas.names)
        if (StringTools.startsWith(name, prefix))
        {
          if (!atlas.first.exists(prefix)) atlas.first.set(prefix, atlas.first.get(name) ?? {w: 0, h: 0});
          return atlas;
        }
    return null;
  }

  static function copyAtlas(source:String, target:String, image:String, report:PsychReport, id:String):Null<PsychAtlas>
  {
    var imageBase = Path.join([source, 'images', image]);
    var base = Path.withoutExtension(Path.withoutDirectory(image));
    var png = imageBase + '.png';
    var xml = imageBase + '.xml';
    var txt = imageBase + '.txt';
    if (FileSystem.exists(png) && FileSystem.exists(xml))
    {
      File.copy(png, Path.join([target, base + '.png']));
      File.copy(xml, Path.join([target, base + '.xml']));
      var names:Array<String> = [];
      var first:Map<String, {w:Float, h:Float}> = [];
      try
      {
        for (element in Xml.parse(File.getContent(xml)).firstElement().elements())
        {
          if (element.nodeName != 'SubTexture') continue;
          var name = element.get('name');
          names.push(name);
          var width = element.get('frameWidth') ?? element.get('width');
          var height = element.get('frameHeight') ?? element.get('height');
          first.set(name, {w: Std.parseFloat(width), h: Std.parseFloat(height)});
        }
      }
      catch (error:Dynamic)
      {
        report.warn('Character "$id": could not read "$image.xml": ' + Std.string(error));
      }
      return {base: base, kind: 'sparrow', names: names, first: first};
    }
    if (FileSystem.exists(png) && FileSystem.exists(txt))
    {
      File.copy(png, Path.join([target, base + '.png']));
      File.copy(txt, Path.join([target, base + '.txt']));
      report.warn('Character "$id": packer atlas "$image" copied, but its sprite size is not read, so its position may be off.');
      return {base: base, kind: 'packer', names: [], first: new Map<String, {w:Float, h:Float}>()};
    }
    if (FileSystem.exists(Path.join([imageBase, 'Animation.json'])))
    {
      copyFolder(imageBase, Path.join([target, base]));
      report.warn('Character "$id": Animate atlas "$image" copied, but its sprite size is not read, so its position may be off.');
      return {base: base, kind: 'animateatlas', names: [], first: new Map<String, {w:Float, h:Float}>()};
    }
    report.warn('Character "$id": image "$image" was not found.');
    return null;
  }

  static function copyIcon(source:String, target:String, id:String, iconName:String, report:PsychReport):Void
  {
    for (candidate in ['icons/icon-$iconName', 'icons/$iconName'])
    {
      var png = Path.join([source, 'images', candidate + '.png']);
      if (FileSystem.exists(png))
      {
        File.copy(png, Path.join([target, 'icon-$id.png']));
        return;
      }
    }
    report.warn('Character "$id": health icon "$iconName" was not found. The default icon will be used.');
  }

  static function copyFolder(from:String, to:String):Void
  {
    FileSystem.createDirectory(to);
    for (name in FileSystem.readDirectory(from))
    {
      var source = Path.join([from, name]);
      if (FileSystem.isDirectory(source)) copyFolder(source, Path.join([to, name]));
      else
        File.copy(source, Path.join([to, name]));
    }
  }

  static function isDirectory(path:String):Bool
  {
    return FileSystem.exists(path) && FileSystem.isDirectory(path);
  }
}
#end
