package luaslice.modchart;

import luaslice.modchart.ModchartData.ModchartEvent;

private typedef Segment =
{
  var beat:Float;
  var duration:Float;
  var from:Float;
  var to:Float;
  var ease:Null<Float->Float>;
}

/**
 * The value of every modifier over the whole song.
 *
 * `valueAt` depends only on the beat it is given. Nothing is replayed or remembered between calls,
 * so the game and the editor can jump to any point of the song, forwards or backwards.
 */
class ModchartTimeline
{
  static inline var CHANNEL_COUNT:Int = ModchartData.STRUMLINE_COUNT * ModchartData.KEY_COUNT;

  /**
   * One sorted segment list per modifier and lane, or null where nothing is animated.
   */
  var tracks:Array<Null<Array<Segment>>> = [];

  public var isEmpty(default, null):Bool = true;

  /**
   * @param events The parsed events. Of two events on the same beat, the later one in the list wins.
   * @param resolveEase Returns the easing function for a name, or null when there is no such function.
   * @param warnings Receives a message for every unknown easing name.
   */
  public function new(events:Array<ModchartEvent>, resolveEase:String->Null<Float->Float>, ?warnings:Array<String>)
  {
    for (_ in 0...ModchartMod.COUNT * CHANNEL_COUNT)
      tracks.push(null);

    var sorted:Array<ModchartEvent> = events.copy();
    haxe.ds.ArraySort.sort(sorted, (a, b) -> (a.beat < b.beat) ? -1 : ((a.beat > b.beat) ? 1 : 0));

    var unknownEases:Array<String> = [];
    for (event in sorted)
    {
      var ease:Null<Float->Float> = null;
      if (event.duration > 0 && event.ease != 'linear')
      {
        ease = resolveEase(event.ease);
        if (ease == null && unknownEases.indexOf(event.ease) < 0)
        {
          unknownEases.push(event.ease);
          if (warnings != null) warnings.push('Unknown ease "${event.ease}", using linear.');
        }
      }

      for (strumline in 0...ModchartData.STRUMLINE_COUNT)
      {
        if (event.strumline != ModchartData.BOTH && event.strumline != strumline) continue;
        for (lane in 0...ModchartData.KEY_COUNT)
        {
          if (event.lane != ModchartData.ALL_LANES && event.lane != lane) continue;
          addSegment(trackIndex(event.mod, strumline, lane), event, ease);
        }
      }
    }
  }

  function addSegment(index:Int, event:ModchartEvent, ease:Null<Float->Float>):Void
  {
    var track:Null<Array<Segment>> = tracks[index];
    if (track == null) tracks[index] = track = [];

    // An event that starts while another is still easing takes over from wherever that one had got to.
    // On the same beat this also gives "jump to a value, then ease away from it": the instant event
    // goes first in the list, and the eased one starts from its value.
    var from:Float = track.length == 0 ? 0 : evaluate(track[track.length - 1], event.beat);

    track.push({
      beat: event.beat,
      duration: event.duration,
      from: from,
      to: event.value,
      ease: ease
    });
    isEmpty = false;
  }

  public function valueAt(mod:ModchartMod, strumline:Int, lane:Int, beat:Float):Float
  {
    var track:Null<Array<Segment>> = tracks[trackIndex(mod, strumline, lane)];
    if (track == null || beat < track[0].beat) return 0;

    // Find the last segment that has started.
    var low:Int = 0;
    var high:Int = track.length - 1;
    while (low < high)
    {
      var middle:Int = (low + high + 1) >> 1;
      if (track[middle].beat <= beat) low = middle;
      else
        high = middle - 1;
    }
    return evaluate(track[low], beat);
  }

  static function evaluate(segment:Segment, beat:Float):Float
  {
    if (segment.duration <= 0 || beat >= segment.beat + segment.duration) return segment.to;

    var progress:Float = (beat - segment.beat) / segment.duration;
    if (progress <= 0) return segment.from;
    if (segment.ease != null) progress = segment.ease(progress);
    return segment.from + (segment.to - segment.from) * progress;
  }

  static inline function trackIndex(mod:ModchartMod, strumline:Int, lane:Int):Int
  {
    return ((mod : Int) * CHANNEL_COUNT) + (strumline * ModchartData.KEY_COUNT) + lane;
  }
}
