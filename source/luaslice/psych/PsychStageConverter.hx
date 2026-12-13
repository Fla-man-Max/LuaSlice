package luaslice.psych;

#if sys
import haxe.Json;
import haxe.io.Path;
import luaslice.psych.PsychCharacterConverter.PsychCharacterInfo;
import sys.FileSystem;
import sys.io.File;

typedef PsychStageUsers =
{
  var player:String;
  var opponent:String;
  var girlfriend:String;
}

class PsychStageConverter
{
  static final DEFAULT_BOYFRIEND:Array<Float> = [770, 100];
  static final DEFAULT_GIRLFRIEND:Array<Float> = [400, 130];
  static final DEFAULT_OPPONENT:Array<Float> = [100, 100];

  public static function read(source:String):Map<String, Dynamic>
  {
    var result:Map<String, Dynamic> = [];
    var folder = Path.join([source, 'stages']);
    if (!FileSystem.exists(folder) || !FileSystem.isDirectory(folder)) return result;
    for (file in FileSystem.readDirectory(folder))
    {
      if (Path.extension(file).toLowerCase() != 'json') continue;
      try
      {
        result.set(Path.withoutExtension(file), Json.parse(File.getContent(Path.join([folder, file]))));
      }
      catch (_:Dynamic) {}
    }
    return result;
  }

  public static function convert(source:String, output:String, report:PsychReport, stages:Map<String, Dynamic>, characters:Map<String, PsychCharacterInfo>,
      users:Map<String, PsychStageUsers>):Void
  {
    var ids = [for (id in stages.keys()) id];
    ids.sort(Reflect.compare);
    for (id in ids)
    {
      try
      {
        convertOne(source, output, id, stages.get(id), characters, users.get(id), report);
      }
      catch (error:Dynamic)
      {
        report.warn('Stage "$id" could not be converted: ' + Std.string(error));
      }
    }
  }

  static function convertOne(source:String, output:String, id:String, data:Dynamic, characters:Map<String, PsychCharacterInfo>, users:Null<PsychStageUsers>,
      report:PsychReport):Void
  {
    var target = Path.join([output, 'gameplay', 'stages', id]);
    FileSystem.createDirectory(target);

    var objects:Array<Dynamic> = data.objects ?? [];
    var props:Array<Dynamic> = [];
    var slotZ:Map<String, Int> = [];
    var usedNames:Map<String, Bool> = [];
    for (index in 0...objects.length)
    {
      var object = objects[index];
      var type = Std.string(object.type);
      var z = (index + 1) * 10;
      switch (type)
      {
        case 'gf' | 'gfGroup':
          slotZ.set('gf', z);
        case 'dad' | 'dadGroup':
          slotZ.set('dad', z);
        case 'boyfriend' | 'boyfriendGroup':
          slotZ.set('bf', z);
        case 'sprite' | 'animatedSprite' | 'square':
          var prop = convertProp(source, target, id, object, z, usedNames, report);
          if (prop != null) props.push(prop);
        default:
          report.warn('Stage "$id": object type "$type" is not supported and was skipped.');
      }
    }

    var topZ = (objects.length + 1) * 10;
    var bf:Array<Float> = floats(data.boyfriend, DEFAULT_BOYFRIEND);
    var dad:Array<Float> = floats(data.opponent, DEFAULT_OPPONENT);
    var gf:Array<Float> = floats(data.girlfriend, DEFAULT_GIRLFRIEND);
    var cameraBf:Array<Float> = floats(data.camera_boyfriend, [0, 0]);
    var cameraDad:Array<Float> = floats(data.camera_opponent, [0, 0]);
    var cameraGf:Array<Float> = floats(data.camera_girlfriend, [0, 0]);

    var result:Dynamic = {
      version: '1.0.0',
      name: id,
      cameraZoom: data.defaultZoom ?? 0.9,
      cameraSpeed: data.camera_speed ?? 1.0,
      props: props,
      characters: {
        bf: slot(bf, cameraBf, slotZ.get('bf') ?? topZ + 300, users?.player, characters, 219.5, 785),
        dad: slot(dad, cameraDad, slotZ.get('dad') ?? topZ + 200, users?.opponent, characters, 235, 785),
        gf: slot(gf, cameraGf, slotZ.get('gf') ?? topZ + 100, users?.girlfriend, characters, 351.5, 657)
      }
    };
    File.saveContent(Path.join([target, '$id.json']), Json.stringify(result, null, '  ') + '\n');
    if (objects.length == 0) report.info('Stage "$id" has no objects. Its look usually comes from a script, which is not converted yet.');
    report.info('Stage "$id" converted (${props.length} objects).');
  }

  static function slot(position:Array<Float>, camera:Array<Float>, zIndex:Int, user:Null<String>, characters:Map<String, PsychCharacterInfo>, defaultOriginX:Float,
      defaultOriginY:Float):Dynamic
  {
    var info = user == null ? null : characters.get(user);
    var originX = info == null ? defaultOriginX : info.originX;
    var originY = info == null ? defaultOriginY : info.originY;
    return {
      zIndex: zIndex,
      position: [position[0] + originX, position[1] + originY],
      cameraOffsets: camera
    };
  }

  static function convertProp(source:String, target:String, stageId:String, object:Dynamic, zIndex:Int, usedNames:Map<String, Bool>, report:PsychReport):Null<Dynamic>
  {
    var type = Std.string(object.type);
    var name = uniqueName(Std.string(object.name ?? type + zIndex), usedNames);
    var position:Array<Float> = [num(object.x), num(object.y)];
    var scale:Array<Float> = floats(object.scale, [1, 1]);
    var prop:Dynamic = {
      name: name,
      zIndex: zIndex,
      position: position,
      scale: scale,
      scroll: floats(object.scroll, [1, 1]),
      danceEvery: 0,
      isPixel: object.antialiasing == false
    };
    if (object.alpha != null) prop.alpha = object.alpha;
    if (object.angle != null) prop.angle = object.angle;
    if (object.flipX == true) prop.flipX = true;
    if (object.flipY == true) prop.flipY = true;
    if (object.color != null && type != 'square') prop.color = colorText(Std.string(object.color));

    if (type == 'square')
    {
      prop.assetPath = colorText(Std.string(object.color ?? 'FFFFFF'));
      prop.scale = scale;
      prop.animType = 'sparrow';
      prop.animations = [];
      return prop;
    }

    var image = Std.string(object.image ?? '');
    var copied = copyImage(source, target, stageId, image, name, report);
    if (copied == null) return null;
    prop.assetPath = 'gameplay/stages/$stageId/' + copied.base;
    prop.animType = copied.kind;
    var animations:Array<Dynamic> = [];
    var list:Array<Dynamic> = object.animations ?? [];
    for (anim in list)
    {
      var entry:Dynamic = {name: Std.string(anim.anim), prefix: Std.string(anim.name)};
      if (anim.fps != null) entry.frameRate = anim.fps;
      if (anim.loop == true) entry.looped = true;
      var indices:Array<Dynamic> = anim.indices ?? [];
      if (indices.length > 0) entry.frameIndices = indices;
      var offsets:Array<Dynamic> = anim.offsets ?? [];
      if (offsets.length >= 2) entry.offsets = [offsets[0], offsets[1]];
      animations.push(entry);
    }
    prop.animations = animations;
    if (object.firstAnimation != null) prop.startingAnimation = Std.string(object.firstAnimation);
    return prop;
  }

  static function copyImage(source:String, target:String, stageId:String, image:String, name:String, report:PsychReport):Null<{base:String, kind:String}>
  {
    var imageBase = Path.join([source, 'images', image]);
    var base = Path.withoutExtension(Path.withoutDirectory(image));
    var png = imageBase + '.png';
    if (!FileSystem.exists(png))
    {
      report.warn('Stage "$stageId": image "$image" for "$name" was not found, so the object was skipped.');
      return null;
    }
    File.copy(png, Path.join([target, base + '.png']));
    var kind = 'sparrow';
    if (FileSystem.exists(imageBase + '.xml')) File.copy(imageBase + '.xml', Path.join([target, base + '.xml']));
    else if (FileSystem.exists(imageBase + '.txt'))
    {
      File.copy(imageBase + '.txt', Path.join([target, base + '.txt']));
      kind = 'packer';
    }
    return {base: base, kind: kind};
  }

  static function uniqueName(name:String, used:Map<String, Bool>):String
  {
    var result = name;
    var count = 2;
    while (used.exists(result)) result = name + '-' + count++;
    used.set(result, true);
    return result;
  }

  static function colorText(value:String):String
  {
    if (value.charAt(0) == '#' || value.indexOf('0x') == 0) return value;
    return '#' + value;
  }

  static function floats(value:Dynamic, fallback:Array<Float>):Array<Float>
  {
    var list:Array<Dynamic> = value;
    if (list == null || list.length < 2) return fallback.copy();
    return [Std.parseFloat(Std.string(list[0])), Std.parseFloat(Std.string(list[1]))];
  }

  static function num(value:Dynamic):Float
  {
    return value == null ? 0 : Std.parseFloat(Std.string(value));
  }
}
#end
