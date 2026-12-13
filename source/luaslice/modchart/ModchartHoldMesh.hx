package luaslice.modchart;

/**
 * Where the middle of a hold trail is drawn, and how wide it is there.
 */
class ModchartHoldPoint
{
  public var x:Float = 0;
  public var y:Float = 0;
  public var width:Float = 0;

  public function new() {}
}

/**
 * The parts of a hold trail's graphic. Lengths are in pixels along the hold, measured from its head
 * (the end that reaches the receptor first), the same way `SustainTrail.updateClipping` lays them out.
 */
class ModchartHoldShape
{
  /**
   * The length of the trail that is left.
   */
  public var length:Float = 0;

  /**
   * The height of the hold graphic after zoom. The body texture repeats once per this many pixels.
   */
  public var textureHeight:Float = 1;

  /**
   * `SustainTrail.endOffset`: the part of the end cap that sits before the end of the note.
   */
  public var endOffset:Float = 0.5;

  /**
   * `SustainTrail.bottomClip`: how far down the texture the end cap goes.
   */
  public var bottomClip:Float = 0.9;

  /**
   * The left edge of the body in the texture, and the width of each of the body and end cap columns.
   */
  public var bodyU:Float = 0;

  public var columnWidth:Float = 0.125;

  /**
   * Only this stretch of the hold is built, which keeps very long holds cheap.
   */
  public var visibleFrom:Float = Math.NEGATIVE_INFINITY;

  public var visibleTo:Float = Math.POSITIVE_INFINITY;

  public function new() {}
}

/**
 * A hold trail bent along any path, as the triangle mesh `SustainTrail` draws.
 *
 * Both edges of every row stay level with each other. A hold travels mostly up and down the screen, and
 * this way it can reverse direction, or pass through the moment where it has no height, without twisting.
 */
class ModchartHoldMesh
{
  /**
   * The longest straight piece of a curve, in pixels.
   */
  public static inline var SEGMENT_LENGTH:Float = 24;

  static inline var MAXIMUM_SEGMENTS:Int = 128;

  /**
   * x, y pairs, two per row: the left edge, then the right.
   */
  public var vertices(default, null):Array<Float> = [];

  public var uvs(default, null):Array<Float> = [];
  public var indices(default, null):Array<Int> = [];

  public var minX(default, null):Float = 0;
  public var minY(default, null):Float = 0;
  public var maxX(default, null):Float = 0;
  public var maxY(default, null):Float = 0;

  var point:ModchartHoldPoint = new ModchartHoldPoint();

  public function new() {}

  public var isEmpty(get, never):Bool;

  function get_isEmpty():Bool
  {
    return indices.length == 0;
  }

  /**
   * @param sample Fills in the point at a distance along the hold from its head.
   */
  public function build(shape:ModchartHoldShape, sample:(along:Float, point:ModchartHoldPoint) -> Void):Void
  {
    vertices.resize(0);
    uvs.resize(0);
    indices.resize(0);
    minX = minY = Math.POSITIVE_INFINITY;
    maxX = maxY = Math.NEGATIVE_INFINITY;

    if (shape.length <= 0 || shape.textureHeight <= 0) return;

    var capHead:Float = shape.textureHeight * shape.endOffset;
    var bodyEnd:Float = Math.max(0, shape.length - capHead);
    var capEnd:Float = shape.length + shape.textureHeight * (shape.bottomClip - shape.endOffset);

    // The body, with its texture anchored to the end cap so it does not slide while the hold is eaten.
    addStrip(shape, sample, 0, bodyEnd, shape.bodyU, (-bodyEnd) / shape.textureHeight, 0);

    // A hold shorter than its end cap shows only the bottom part of the cap.
    var capTopV:Float = shape.length > capHead ? 0 : (capHead - shape.length) / shape.textureHeight;
    addStrip(shape, sample, bodyEnd, capEnd, shape.bodyU + shape.columnWidth, capTopV, shape.bottomClip);
  }

  function addStrip(shape:ModchartHoldShape, sample:(Float, ModchartHoldPoint) -> Void, start:Float, end:Float, u:Float, startV:Float, endV:Float):Void
  {
    var from:Float = Math.max(start, shape.visibleFrom);
    var to:Float = Math.min(end, shape.visibleTo);
    if (to <= from) return;

    var segments:Int = Math.ceil((to - from) / SEGMENT_LENGTH);
    if (segments < 1) segments = 1;
    if (segments > MAXIMUM_SEGMENTS) segments = MAXIMUM_SEGMENTS;

    var firstRow:Int = Std.int(vertices.length / 4);
    for (row in 0...segments + 1)
    {
      var along:Float = from + (to - from) * row / segments;
      sample(along, point);

      var left:Float = point.x - point.width / 2;
      var right:Float = point.x + point.width / 2;
      vertices.push(left);
      vertices.push(point.y);
      vertices.push(right);
      vertices.push(point.y);

      var v:Float = startV + (endV - startV) * (along - start) / (end - start);
      uvs.push(u);
      uvs.push(v);
      uvs.push(u + shape.columnWidth);
      uvs.push(v);

      if (left < minX) minX = left;
      if (right > maxX) maxX = right;
      if (point.y < minY) minY = point.y;
      if (point.y > maxY) maxY = point.y;
    }

    for (segment in 0...segments)
    {
      var topLeft:Int = (firstRow + segment) * 2;
      indices.push(topLeft);
      indices.push(topLeft + 1);
      indices.push(topLeft + 2);
      indices.push(topLeft + 1);
      indices.push(topLeft + 2);
      indices.push(topLeft + 3);
    }
  }
}
