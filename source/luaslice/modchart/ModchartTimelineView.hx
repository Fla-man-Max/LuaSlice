package luaslice.modchart;

import luaslice.modchart.ModchartData.ModchartEvent;

typedef ModchartTimelineHit =
{
  var event:ModchartEvent;

  /**
   * Whether the point is on the end of the block, which changes how long it takes.
   */
  var onEnd:Bool;
}

/**
 * Where everything sits in the editor's timeline: one row per modifier, beats from left to right.
 */
class ModchartTimelineView
{
  public static inline var MINIMUM_ZOOM:Float = 8;
  public static inline var MAXIMUM_ZOOM:Float = 256;

  /**
   * The countdown is 4 beats long; this leaves some room before it.
   */
  public static inline var FIRST_BEAT:Float = -8;

  /**
   * Instant events and very short ones are drawn at least this wide.
   */
  public static inline var MINIMUM_BLOCK:Float = 10;

  static inline var END_HANDLE:Float = 6;

  /**
   * The area the rows fill, not counting the ruler or the row names.
   */
  public var x:Float = 0;

  public var y:Float = 0;
  public var width:Float = 800;
  public var rowHeight:Float = 18;

  public var pixelsPerBeat:Float = 48;
  public var scrollBeat:Float = -4;

  public var height(get, never):Float;

  function get_height():Float
  {
    return rowHeight * ModchartMod.COUNT;
  }

  public function new() {}

  public inline function beatToX(beat:Float):Float
  {
    return x + (beat - scrollBeat) * pixelsPerBeat;
  }

  public inline function xToBeat(position:Float):Float
  {
    return scrollBeat + (position - x) / pixelsPerBeat;
  }

  public inline function rowY(row:Int):Float
  {
    return y + row * rowHeight;
  }

  /**
   * @return The row at a height, or -1.
   */
  public function rowAt(positionY:Float):Int
  {
    if (positionY < y || positionY >= y + height) return -1;
    return Std.int((positionY - y) / rowHeight);
  }

  public function blockWidth(event:ModchartEvent):Float
  {
    return Math.max(MINIMUM_BLOCK, event.duration * pixelsPerBeat);
  }

  /**
   * An instant event is centered on its beat; a longer one starts there.
   */
  public function blockX(event:ModchartEvent):Float
  {
    return beatToX(event.beat) - (event.duration > 0 ? 0 : MINIMUM_BLOCK / 2);
  }

  /**
   * @return Every block at a point, the one drawn on top first.
   */
  public function hitTest(events:Array<ModchartEvent>, positionX:Float, positionY:Float):Array<ModchartTimelineHit>
  {
    var hits:Array<ModchartTimelineHit> = [];
    var row:Int = rowAt(positionY);
    if (row < 0 || positionX < x || positionX > x + width) return hits;

    var index:Int = events.length;
    while (index-- > 0)
    {
      var event:ModchartEvent = events[index];
      if ((event.mod : Int) != row) continue;

      var left:Float = blockX(event);
      var right:Float = left + blockWidth(event);
      if (positionX < left || positionX > right) continue;

      hits.push({event: event, onEnd: event.duration > 0 && right - left > END_HANDLE * 2 && positionX >= right - END_HANDLE});
    }
    return hits;
  }

  /**
   * @param step The size of the grid in beats, or 0 for no snapping.
   */
  public static function snap(beat:Float, step:Float):Float
  {
    return step <= 0 ? beat : Math.fround(beat / step) * step;
  }

  /**
   * Zooms while the beat under `position` stays where it is.
   */
  public function zoomAt(position:Float, factor:Float):Void
  {
    var anchor:Float = xToBeat(position);
    pixelsPerBeat = Math.min(MAXIMUM_ZOOM, Math.max(MINIMUM_ZOOM, pixelsPerBeat * factor));
    scrollTo(anchor - (position - x) / pixelsPerBeat);
  }

  public function scrollTo(beat:Float):Void
  {
    scrollBeat = Math.max(FIRST_BEAT, beat);
  }

  /**
   * Turns the page when a beat has left the visible part.
   */
  public function follow(beat:Float):Void
  {
    var position:Float = beatToX(beat);
    if (position < x || position > x + width * 0.9) scrollTo(beat - width * 0.2 / pixelsPerBeat);
  }
}
