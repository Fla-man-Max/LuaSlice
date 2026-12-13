package funkin.data.notestyle;

import flixel.util.FlxColor;
import funkin.data.DataError;
import funkin.data.JsonFile;
import funkin.modding.compat.RegistryData;
import funkin.util.Constants;

typedef HudStyleData =
{
  var healthBar:HudHealthBarData;
  var scoreText:HudScoreTextData;
  var icons:HudIconsData;
  var strumlines:HudStrumlinesData;
  var popups:HudPopupsData;
}

typedef HudHealthBarData =
{
  var assetPath:String;
  var scale:Float;
  var isPixel:Bool;
  var distanceFromEdge:Float;
  var offsets:Array<Float>;
  var inset:Float;
  var opponentColor:Array<Int>;
  var playerColor:Array<Int>;
  var matchIconColors:Bool;
}

typedef HudIconsData =
{
  var visible:Bool;
  var scale:Float;
  var offsets:Array<Float>;
  var bop:Bool;
}

typedef HudStrumlinesData =
{
  @:optional var playerOffsets:Array<Float>;
  @:optional var opponentOffsets:Array<Float>;
  var hideOpponent:Bool;
}

typedef HudPopupsData =
{
  @:optional var offsets:Array<Int>;
  var ratingOffsets:Array<Int>;
  var comboOffsets:Array<Int>;
  var ratingScale:Float;
  var comboScale:Float;
  var showRating:Bool;
  var showCombo:Bool;
  var stayTime:Float;
}

typedef HudScoreTextData =
{
  var font:String;
  var x:Float;
  var y:Float;
  var borderColor:Array<Int>;
  var letterSpacing:Int;
  var format:String;
  var botPlayText:String;
  var size:Float;
  var color:Array<Int>;
  var visible:Bool;
}

class HudStyleLoader
{
  static final DEFAULT_HUD:String = '{"healthBar":{"assetPath":"gameplay/general/health-bar","scale":1.0,"isPixel":false,"distanceFromEdge":72,"offsets":[0,0],"inset":4,"opponentColor":[255,0,0],"playerColor":[102,255,51],"matchIconColors":false},"scoreText":{"font":"ui/fonts/vcr-bmp","x":-190,"y":30,"borderColor":[0,0,0],"letterSpacing":-1,"format":"Score: {score}","botPlayText":"Bot Play Enabled","size":1.0,"color":[255,255,255],"visible":true},"icons":{"visible":true,"scale":1.0,"offsets":[0,0],"bop":true},"strumlines":{"hideOpponent":false},"popups":{"ratingOffsets":[0,0],"comboOffsets":[0,0],"ratingScale":1.0,"comboScale":1.0,"showRating":true,"showCombo":true,"stayTime":1.0}}';

  public static var overrides:Map<String, String> = [];

  static function modHudFile(id:String):Null<JsonFile>
  {
    if (overrides.exists(id)) return {fileName: '$id-hud.json', contents: overrides.get(id)};
    #if sys
    var mods:Array<String> = [for (mod in funkin.modding.PolymodHandler.getEnabledMods()) mod.dirName];
    mods.reverse();
    for (dir in mods)
    {
      var path:String = '${funkin.modding.PolymodHandler.MOD_FOLDER}/$dir/gameplay/notestyles/$id/$id-hud.json';
      if (sys.FileSystem.exists(path)) return {fileName: path, contents: sys.io.File.getContent(path)};
    }
    var core:Null<String> = funkin.modding.PolymodHandler.CORE_FOLDER;
    if (core != null)
    {
      var path:String = '$core/gameplay/notestyles/$id/$id-hud.json';
      if (sys.FileSystem.exists(path)) return {fileName: path, contents: sys.io.File.getContent(path)};
    }
    #end
    return null;
  }

  public static function load(styleId:String, ?downscroll:Bool):HudStyleData
  {
    var chain:Array<String> = [];
    var current:Null<String> = styleId;
    while (current != null && chain.length < 8 && !chain.contains(current))
    {
      chain.push(current);
      current = NoteStyleRegistry.instance.fetchEntry(current)?.getFallbackID();
    }
    if (!chain.contains(Constants.DEFAULT_NOTE_STYLE)) chain.push(Constants.DEFAULT_NOTE_STYLE);

    var merged:Dynamic = haxe.Json.parse(DEFAULT_HUD);
    for (id in chain)
    {
      var file:Null<JsonFile> = modHudFile(id);
      if (file == null)
      {
        try
        {
          file = RegistryData.loadEntryData(id, '-hud', 'gameplay/notestyles/', true);
        }
        catch (e)
        {
          continue;
        }
      }

      try
      {
        mergeInto(merged, haxe.Json.parse(file.contents));
        break;
      }
      catch (e)
      {
        trace('HUD style file ${file.fileName} is not valid JSON, skipping it: $e');
      }
    }

    var downscrollLayout:Dynamic = Reflect.field(merged, 'downscroll');
    Reflect.deleteField(merged, 'downscroll');
    if ((downscroll ?? funkin.Preferences.downscroll) && downscrollLayout != null && Type.typeof(downscrollLayout) == TObject) mergeInto(merged, downscrollLayout);

    var result:Null<HudStyleData> = parse(haxe.Json.stringify(merged), styleId);
    if (result == null) result = parse(DEFAULT_HUD, styleId);
    if (result == null) throw 'Could not build the default HUD style';
    return result;
  }

  public static function toColor(rgb:Null<Array<Int>>, fallback:FlxColor):FlxColor
  {
    if (rgb == null || rgb.length < 3) return fallback;
    return FlxColor.fromRGB(rgb[0], rgb[1], rgb[2]);
  }

  static function parse(json:String, styleId:String):Null<HudStyleData>
  {
    var parser = new json2object.JsonParser<HudStyleData>({ignoreUnknownVariables: false});
    parser.fromJson(json, 'hud-style');
    if (parser.errors.length > 0)
    {
      trace('HUD style for "$styleId" has errors, using the default HUD values:');
      for (error in parser.errors) DataError.printError(error);
      return null;
    }
    return parser.value;
  }

  static function mergeInto(target:Dynamic, source:Dynamic):Void
  {
    for (field in Reflect.fields(source))
    {
      var value:Dynamic = Reflect.field(source, field);
      var existing:Dynamic = Reflect.field(target, field);
      if (Type.typeof(value) == TObject && Type.typeof(existing) == TObject) mergeInto(existing, value);
      else
        Reflect.setField(target, field, value);
    }
  }
}
