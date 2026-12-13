package luaslice.modchart;

/**
 * One change to one modifier.
 */
typedef ModchartEvent =
{
  /**
   * When the change starts, in beats from the start of the song. Negative beats fall in the countdown.
   */
  var beat:Float;

  /**
   * How long the change takes, in beats. 0 changes the value instantly.
   */
  var duration:Float;

  var mod:ModchartMod;

  /**
   * The value the modifier ends on.
   */
  var value:Float;

  /**
   * A `FlxEase` function name, such as `linear` or `quadInOut`.
   */
  var ease:String;

  /**
   * `PLAYER`, `OPPONENT` or `BOTH`.
   */
  var strumline:Int;

  /**
   * 0 to 3, or `ALL_LANES`.
   */
  var lane:Int;
}

/**
 * Reads modchart files. Bad entries are skipped and reported, so one typo does not disable the whole chart.
 */
class ModchartData
{
  public static inline var VERSION:String = '1.0.0';
  public static inline var KEY_COUNT:Int = 4;
  public static inline var STRUMLINE_COUNT:Int = 2;

  public static inline var PLAYER:Int = 0;
  public static inline var OPPONENT:Int = 1;
  public static inline var BOTH:Int = -1;
  public static inline var ALL_LANES:Int = -1;

  /**
   * @param contents The JSON text of a modchart file.
   * @param difficulty An entry in `difficulties` with this name replaces the shared events.
   * @param warnings Receives a message for everything that had to be ignored.
   * @return The events, in file order.
   * @throws String When the file as a whole cannot be used.
   */
  public static function parse(contents:String, difficulty:String, warnings:Array<String>):Array<ModchartEvent>
  {
    var root:Dynamic = haxe.Json.parse(contents);
    if (!isObject(root)) throw 'The modchart must be a JSON object.';

    var version:Dynamic = Reflect.field(root, 'version');
    if (!Std.isOfType(version, String)) throw 'The modchart has no "version".';
    if ((version : String).split('.')[0] != VERSION.split('.')[0]) throw 'Unsupported modchart version "$version", expected $VERSION.';

    var events:Dynamic = Reflect.field(root, 'events');
    var difficulties:Dynamic = Reflect.field(root, 'difficulties');
    if (isObject(difficulties))
    {
      var override_:Dynamic = Reflect.field(difficulties, difficulty);
      if (isObject(override_)) events = Reflect.field(override_, 'events');
    }

    if (events == null) return [];
    if (!Std.isOfType(events, Array)) throw '"events" must be a list.';

    var result:Array<ModchartEvent> = [];
    var entries:Array<Dynamic> = events;
    for (index => entry in entries)
    {
      var event:Null<ModchartEvent> = parseEvent(entry, 'Event $index', warnings);
      if (event != null) result.push(event);
    }
    return result;
  }

  static function parseEvent(entry:Dynamic, label:String, warnings:Array<String>):Null<ModchartEvent>
  {
    if (!isObject(entry))
    {
      warnings.push('$label is not an object, skipped.');
      return null;
    }

    var beat:Null<Float> = readNumber(entry, 'beat');
    var value:Null<Float> = readNumber(entry, 'value');
    var modName:Dynamic = Reflect.field(entry, 'mod');
    var mod:Null<ModchartMod> = Std.isOfType(modName, String) ? ModchartMod.fromName(modName) : null;

    if (beat == null || value == null)
    {
      warnings.push('$label needs a numeric "beat" and "value", skipped.');
      return null;
    }
    if (mod == null)
    {
      warnings.push('$label has an unknown "mod" ($modName), skipped.');
      return null;
    }

    var duration:Float = 0;
    if (Reflect.hasField(entry, 'duration'))
    {
      var parsed:Null<Float> = readNumber(entry, 'duration');
      if (parsed == null || parsed < 0) warnings.push('$label has an invalid "duration", using 0.');
      else
        duration = parsed;
    }

    var ease:Dynamic = Reflect.field(entry, 'ease');
    if (ease != null && !Std.isOfType(ease, String))
    {
      warnings.push('$label has an invalid "ease", using linear.');
      ease = null;
    }

    var strumline:Int = BOTH;
    var target:Dynamic = Reflect.field(entry, 'strumline');
    if (target != null)
    {
      if (target == 'player') strumline = PLAYER;
      else if (target == 'opponent') strumline = OPPONENT;
      else if (target != 'both')
      {
        warnings.push('$label has an unknown "strumline" ($target), skipped.');
        return null;
      }
    }

    var lane:Int = ALL_LANES;
    if (Reflect.field(entry, 'lane') != null)
    {
      var parsed:Null<Float> = readNumber(entry, 'lane');
      if (parsed == null || parsed != Math.ffloor(parsed) || parsed < 0 || parsed >= KEY_COUNT)
      {
        warnings.push('$label has a "lane" outside 0-${KEY_COUNT - 1}, skipped.');
        return null;
      }
      lane = Std.int(parsed);
    }

    return {
      beat: beat,
      duration: duration,
      mod: mod,
      value: value,
      ease: ease ?? 'linear',
      strumline: strumline,
      lane: lane
    };
  }

  static function readNumber(source:Dynamic, field:String):Null<Float>
  {
    var raw:Dynamic = Reflect.field(source, field);
    if (!Std.isOfType(raw, Float)) return null;
    var number:Float = raw;
    return Math.isFinite(number) ? number : null;
  }

  static function isObject(value:Dynamic):Bool
  {
    return value != null && Type.typeof(value) == TObject;
  }
}
