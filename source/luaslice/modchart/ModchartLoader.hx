package luaslice.modchart;

import flixel.tweens.FlxEase;
import funkin.util.Constants;
import funkin.util.SerializerUtil;

using StringTools;

/**
 * Finds and reads the modchart of a song, which sits beside its chart:
 * `gameplay/songs/<song>/<song>-modchart.json`, or `<song>-modchart-<variation>.json`.
 */
class ModchartLoader
{
  /**
   * @return The timeline, or null when the song has no modchart or it cannot be used. A broken
   * modchart never stops the song from playing.
   */
  public static function load(songId:String, difficulty:String, variation:String):Null<ModchartTimeline>
  {
    var name:String = fileName(songId, variation);
    var warnings:Array<String> = [];
    var timeline:Null<ModchartTimeline> = null;
    try
    {
      var contents:Null<String> = read(songId, variation);
      if (contents == null) return null;
      timeline = new ModchartTimeline(ModchartData.parse(contents, difficulty, warnings), resolveEase, warnings);
    }
    catch (error:Dynamic)
    {
      trace('[MODCHART] Could not load $name: $error');
      return null;
    }

    for (warning in warnings)
      trace('[MODCHART] $name: $warning');

    return timeline.isEmpty ? null : timeline;
  }

  /**
   * @return The name of a song's modchart file, without its folder.
   */
  public static function fileName(songId:String, variation:String):String
  {
    var suffix:String = variation == Constants.DEFAULT_VARIATION ? '' : '-$variation';
    return '$songId-modchart$suffix.json';
  }

  /**
   * @return The text of the modchart the game would use, from `assets` or a mod, or null.
   */
  public static function read(songId:String, variation:String):Null<String>
  {
    var path = funkin.assets.Paths.json('gameplay/songs/$songId/' + haxe.io.Path.withoutExtension(fileName(songId, variation)), false);
    if (!funkin.assets.Assets.exists(path.toString())) return null;

    // Not `funkin.assets.Assets.getText`, which caches: an edited file has to show up on restart.
    return SerializerUtil.sanitizeJSON(openfl.utils.Assets.getText(path.toString()).trim());
  }

  public static function resolveEase(name:String):Null<Float->Float>
  {
    var ease:Dynamic = Reflect.field(FlxEase, name);
    return Reflect.isFunction(ease) ? ease : null;
  }
}
