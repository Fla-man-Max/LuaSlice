package luaslice.modchart;

/**
 * How one receptor or note differs from where the game would normally draw it.
 */
class ModchartTransform
{
  public var x:Float = 0;
  public var y:Float = 0;

  /**
   * Depth in pixels. Positive is closer to the viewer. `ModchartModifiers.project` folds it into
   * `x`, `y` and `scale`.
   */
  public var z:Float = 0;

  /**
   * The depth as `apply` computed it, kept after `project` to decide what is drawn in front.
   */
  public var depth:Float = 0;

  /**
   * Added rotation, in degrees clockwise.
   */
  public var angle:Float = 0;

  /**
   * Multiplier.
   */
  public var scale:Float = 1;

  /**
   * Multiplier.
   */
  public var alpha:Float = 1;

  public function new() {}

  public function reset():Void
  {
    x = 0;
    y = 0;
    z = 0;
    depth = 0;
    angle = 0;
    scale = 1;
    alpha = 1;
  }
}

/**
 * Where a strumline's receptors rest, in the coordinates of the camera that draws them.
 */
class ModchartGeometry
{
  public var laneCenterX:Array<Float> = [0, 0, 0, 0];
  public var laneCenterY:Array<Float> = [0, 0, 0, 0];
  public var screenWidth:Float = 1280;
  public var screenHeight:Float = 720;

  /**
   * The width of one lane, which sets the size of the wavy modifiers.
   */
  public var laneSize:Float = 112;

  public var downscroll:Bool = false;

  public function new() {}
}

/**
 * The value of every modifier on every lane of one strumline at one moment. Sampled once per frame
 * and then shared by every note.
 */
class ModchartFrame
{
  var values:Array<Float> = [for (_ in 0...ModchartMod.COUNT * ModchartData.KEY_COUNT) 0.0];

  public var beat(default, null):Float = 0;

  public function new() {}

  public function sample(timeline:ModchartTimeline, strumline:Int, beat:Float):Void
  {
    this.beat = beat;
    for (mod in 0...ModchartMod.COUNT)
    {
      for (lane in 0...ModchartData.KEY_COUNT)
      {
        values[mod * ModchartData.KEY_COUNT + lane] = timeline.valueAt(cast mod, strumline, lane, beat);
      }
    }
  }

  public inline function get(mod:ModchartMod, lane:Int):Float
  {
    return values[(mod : Int) * ModchartData.KEY_COUNT + lane];
  }

  /**
   * @return Whether every modifier rests on this lane, so it can be drawn as without a modchart.
   */
  public function isIdle(lane:Int):Bool
  {
    for (mod in 0...ModchartMod.COUNT)
    {
      if (values[mod * ModchartData.KEY_COUNT + lane] != 0) return false;
    }
    return true;
  }
}

/**
 * The math behind each modifier. Pure functions of their arguments.
 */
class ModchartModifiers
{
  /**
   * The distance from the viewer to the playfield, in pixels.
   */
  public static inline var FOCAL_LENGTH:Float = 1000;

  /**
   * Keeps anything pushed to or past the viewer from becoming infinitely large.
   */
  static inline var MINIMUM_DEPTH:Float = FOCAL_LENGTH * 0.1;

  /**
   * @param out Overwritten with the result.
   * @param distance How far the object still has to travel to its receptor, in pixels along the
   * scroll direction. 0 for the receptor itself, negative once past it.
   */
  public static function apply(out:ModchartTransform, frame:ModchartFrame, geometry:ModchartGeometry, lane:Int, distance:Float):Void
  {
    out.reset();

    out.x = frame.get(X, lane);
    out.y = frame.get(Y, lane);
    out.z = frame.get(Z, lane);
    out.depth = out.z;
    out.angle = frame.get(ANGLE, lane);
    out.scale = Math.max(0, 1 + frame.get(SCALE, lane));
    out.alpha = clamp(1 - frame.get(STEALTH, lane), 0, 1);

    // At 1 the receptor sits mirrored across the middle of the screen and notes come from the other side.
    var reverse:Float = frame.get(REVERSE, lane);
    if (reverse != 0)
    {
      var direction:Float = geometry.downscroll ? -1 : 1;
      out.y += reverse * (geometry.screenHeight - 2 * geometry.laneCenterY[lane]);
      out.y += -2 * reverse * distance * direction;
    }

    // Mirrors the whole strumline.
    var flip:Float = frame.get(FLIP, lane);
    if (flip != 0) out.x += flip * (geometry.laneCenterX[ModchartData.KEY_COUNT - 1 - lane] - geometry.laneCenterX[lane]);

    // Swaps each pair of neighbouring lanes.
    var invert:Float = frame.get(INVERT, lane);
    if (invert != 0) out.x += invert * (geometry.laneCenterX[lane ^ 1] - geometry.laneCenterX[lane]);

    var drunk:Float = frame.get(DRUNK, lane);
    if (drunk != 0)
    {
      var phase:Float = frame.beat + lane * 0.2 + distance * 10 / geometry.screenHeight;
      out.x += drunk * Math.cos(phase) * geometry.laneSize * 0.5;
    }

    var tipsy:Float = frame.get(TIPSY, lane);
    if (tipsy != 0) out.y += tipsy * Math.cos(frame.beat * 1.2 + lane * 1.8) * geometry.laneSize * 0.4;

    var beatAmount:Float = frame.get(BEAT, lane);
    if (beatAmount != 0)
    {
      out.x += beatAmount * beatPulse(frame.beat) * Math.cos(distance / 30) * geometry.laneSize * 0.18;
    }
  }

  /**
   * A kick on every beat that alternates sides: -1 to 1, peaking exactly on the beat.
   */
  public static function beatPulse(beat:Float):Float
  {
    var rise:Float = 0.2;
    var fall:Float = 0.3;
    var shifted:Float = beat + rise;
    var whole:Float = Math.ffloor(shifted);
    var part:Float = shifted - whole;
    if (part >= rise + fall) return 0;

    var strength:Float = part < rise ? part / rise : 1 - (part - rise) / fall;
    var side:Float = (whole % 2 == 0) ? 1 : -1;
    return strength * strength * side;
  }

  /**
   * Turns depth into perspective, with the vanishing point in the middle of the screen. Call after
   * `apply`.
   *
   * @param centerX Where the object's center would be drawn without the modchart.
   * @param centerY Where the object's center would be drawn without the modchart.
   */
  public static function project(out:ModchartTransform, geometry:ModchartGeometry, centerX:Float, centerY:Float):Void
  {
    if (out.z == 0) return;

    var factor:Float = FOCAL_LENGTH / Math.max(FOCAL_LENGTH - out.z, MINIMUM_DEPTH);
    var originX:Float = geometry.screenWidth / 2;
    var originY:Float = geometry.screenHeight / 2;

    out.x = originX + (centerX + out.x - originX) * factor - centerX;
    out.y = originY + (centerY + out.y - originY) * factor - centerY;
    out.scale *= factor;
    out.z = 0;
  }

  static inline function clamp(value:Float, minimum:Float, maximum:Float):Float
  {
    return value < minimum ? minimum : (value > maximum ? maximum : value);
  }
}
