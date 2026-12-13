package luaslice.modchart;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.tile.FlxDrawTrianglesItem.DrawData;
import funkin.Conductor;
import funkin.play.notes.Strumline;
import funkin.play.notes.SustainTrail;
import funkin.util.Constants;
import luaslice.modchart.ModchartHoldMesh.ModchartHoldPoint;
import luaslice.modchart.ModchartHoldMesh.ModchartHoldShape;
import luaslice.modchart.ModchartModifiers.ModchartFrame;
import luaslice.modchart.ModchartModifiers.ModchartGeometry;
import luaslice.modchart.ModchartModifiers.ModchartTransform;

/**
 * Draws one strumline through a modchart.
 *
 * Sprites are only changed while they are being drawn: `apply` before drawing, `restore` right after.
 * Everything else (input, note cleanup, scripts and tweens) keeps seeing the positions the game
 * gave them, so a modchart never changes how a song plays and never fights a script that moves notes.
 *
 * Hold trails bend by sampling the same modifiers along their length. `angle` does not affect them.
 */
@:access(funkin.play.notes.Strumline)
@:access(funkin.play.notes.SustainTrail)
class ModchartPlayfield
{
  /**
   * Replace it to show an edited modchart.
   */
  public var timeline:ModchartTimeline;

  var strumlineIndex:Int;

  var frame:ModchartFrame = new ModchartFrame();
  var geometry:ModchartGeometry = new ModchartGeometry();
  var transform:ModchartTransform = new ModchartTransform();

  /**
   * The receptor results of the current frame, which splashes and hold covers share.
   */
  var receptorTransforms:Array<ModchartTransform> = [for (_ in 0...ModchartData.KEY_COUNT) new ModchartTransform()];

  /**
   * What each changed sprite looked like before. Entries are reused from frame to frame.
   */
  var saved:Array<SavedSprite> = [];

  var savedCount:Int = 0;

  var bentHolds:Array<BentHold> = [];
  var bentHoldCount:Int = 0;
  var holdMesh:ModchartHoldMesh = new ModchartHoldMesh();
  var holdShape:ModchartHoldShape = new ModchartHoldShape();

  /**
   * The hold being bent, for `sampleHold`.
   */
  var holdLane:Int = 0;

  var holdCenterX:Float = 0;
  var holdHeadY:Float = 0;
  var holdHeadDistance:Float = 0;
  var holdWidth:Float = 0;

  /**
   * The depth of every sprite that is not on the flat plane this frame.
   */
  var depths:haxe.ds.ObjectMap<FlxSprite, Float> = new haxe.ds.ObjectMap();

  var hasDepth:Bool = false;
  var reordered:Array<SavedOrder> = [];

  /**
   * @param strumlineIndex `ModchartData.PLAYER` or `ModchartData.OPPONENT`.
   */
  public function new(timeline:ModchartTimeline, strumlineIndex:Int)
  {
    this.timeline = timeline;
    this.strumlineIndex = strumlineIndex;
  }

  public function apply(strumline:Strumline):Void
  {
    savedCount = 0;
    bentHoldCount = 0;
    if (hasDepth) depths.clear();
    hasDepth = false;

    var conductor:Conductor = strumline.conductorInUse;
    frame.sample(timeline, strumlineIndex, beatAt(conductor, conductor.songPosition));
    measure(strumline);

    var pixelsPerMs:Float = Constants.PIXELS_PER_MS * strumline.scrollSpeed;

    for (lane in 0...ModchartData.KEY_COUNT)
    {
      var receptorTransform:ModchartTransform = receptorTransforms[lane];
      ModchartModifiers.apply(receptorTransform, frame, geometry, lane, 0);
      ModchartModifiers.project(receptorTransform, geometry, geometry.laneCenterX[lane], geometry.laneCenterY[lane]);

      var receptor = strumline.strumlineNotes.members[lane];
      if (receptor != null && !frame.isIdle(lane)) move(receptor, receptorTransform);
    }

    for (note in strumline.notes.members)
    {
      if (note == null || !note.alive) continue;
      var lane:Int = (note.direction : Int) % ModchartData.KEY_COUNT;
      if (frame.isIdle(lane)) continue;

      var distance:Float = strumline.noteDistance(note.direction, note.strumTime) * pixelsPerMs;
      ModchartModifiers.apply(transform, frame, geometry, lane, distance);
      ModchartModifiers.project(transform, geometry, visualCenterX(note), visualCenterY(note));
      move(note, transform);
    }

    for (holdNote in strumline.holdNotes.members)
    {
      if (holdNote == null || !holdNote.alive) continue;
      bend(strumline, holdNote);
    }

    for (splash in strumline.noteSplashes.members)
    {
      if (splash == null || !splash.alive) continue;
      var lane:Int = (splash.noteDirection : Int) % ModchartData.KEY_COUNT;
      if (!frame.isIdle(lane)) move(splash, receptorTransforms[lane]);
    }

    for (cover in strumline.noteHoldCovers.members)
    {
      if (cover == null || !cover.alive || cover.holdNote == null || cover.glow == null) continue;
      var lane:Int = (cover.holdNote.noteDirection : Int) % ModchartData.KEY_COUNT;
      if (!frame.isIdle(lane)) move(cover.glow, receptorTransforms[lane]);
    }

    if (hasDepth)
    {
      sortByDepth(cast strumline.strumlineNotes.members);
      sortByDepth(cast strumline.holdNotes.members);
      sortByDepth(cast strumline.notes.members);
    }
  }

  public function restore():Void
  {
    while (reordered.length > 0)
      reordered.pop().restore();

    while (bentHoldCount > 0)
    {
      bentHoldCount--;
      bentHolds[bentHoldCount].restore();
    }

    // Backwards, so a sprite that was moved twice ends on its first saved state.
    while (savedCount > 0)
    {
      savedCount--;
      saved[savedCount].restore();
    }
  }

  function bend(strumline:Strumline, hold:SustainTrail):Void
  {
    holdLane = (hold.noteDirection : Int) % ModchartData.KEY_COUNT;
    // Something else is already building this trail's mesh.
    if (hold.customVertexData || hold.graphic == null || frame.isIdle(holdLane)) return;

    var direction:Float = geometry.downscroll ? -1 : 1;
    var length:Float = hold.graphicHeight;

    // The head is the top of the trail, or the bottom in downscroll.
    var top:Float = hold.y - hold.offset.y;
    holdHeadY = geometry.downscroll ? top + length : top;
    holdCenterX = hold.x - hold.offset.x + hold.graphicWidth / 2;
    holdWidth = hold.graphicWidth;

    // Where the head of a trail sits when it has reached its receptor.
    var restingHeadY:Float = strumline.y - Strumline.INITIAL_OFFSET + Strumline.STRUMLINE_SIZE / 2 - hold.offset.y;
    holdHeadDistance = (holdHeadY - restingHeadY) * direction;

    holdShape.length = length;
    holdShape.textureHeight = hold.graphic.height * hold.zoom;
    holdShape.endOffset = hold.endOffset;
    holdShape.bottomClip = hold.bottomClip;
    holdShape.columnWidth = 1 / hold.holdColumns;
    holdShape.bodyU = hold.holdRgbStyle != null ? 0 : (hold.noteDirection : Int) % 4 / 4;
    holdShape.visibleFrom = -geometry.screenHeight - holdHeadDistance;
    holdShape.visibleTo = 2 * geometry.screenHeight - holdHeadDistance;

    holdMesh.build(holdShape, sampleHold);

    // Transparency and depth follow the head.
    ModchartModifiers.apply(transform, frame, geometry, holdLane, holdHeadDistance);
    if (savedCount == saved.length) saved.push(new SavedSprite());
    saved[savedCount++].capture(hold);
    hold.alpha *= holdMesh.isEmpty ? 0 : transform.alpha;
    setDepth(hold, transform.depth);

    if (holdMesh.isEmpty) return;

    if (bentHoldCount == bentHolds.length) bentHolds.push(new BentHold());
    bentHolds[bentHoldCount++].apply(hold, holdMesh);
  }

  function sampleHold(along:Float, point:ModchartHoldPoint):Void
  {
    var baseY:Float = holdHeadY + along * (geometry.downscroll ? -1 : 1);
    ModchartModifiers.apply(transform, frame, geometry, holdLane, holdHeadDistance + along);
    ModchartModifiers.project(transform, geometry, holdCenterX, baseY);

    point.x = holdCenterX + transform.x;
    point.y = baseY + transform.y;
    point.width = holdWidth * transform.scale;
  }

  function move(sprite:FlxSprite, change:ModchartTransform):Void
  {
    if (savedCount == saved.length) saved.push(new SavedSprite());
    saved[savedCount++].capture(sprite);

    sprite.x += change.x;
    sprite.y += change.y;
    sprite.angle += change.angle;
    sprite.scale.set(sprite.scale.x * change.scale, sprite.scale.y * change.scale);
    sprite.alpha *= change.alpha;
    setDepth(sprite, change.depth);
  }

  function setDepth(sprite:FlxSprite, depth:Float):Void
  {
    if (depth == 0) return;
    depths.set(sprite, depth);
    hasDepth = true;
  }

  /**
   * Draws farther sprites first. The list gets its own order back in `restore`, because the game
   * relies on it.
   */
  function sortByDepth(members:Array<FlxSprite>):Void
  {
    reordered.push(new SavedOrder(members));
    haxe.ds.ArraySort.sort(members, compareDepth);
  }

  function compareDepth(first:FlxSprite, second:FlxSprite):Int
  {
    var firstDepth:Float = depthOf(first);
    var secondDepth:Float = depthOf(second);
    return firstDepth < secondDepth ? -1 : (firstDepth > secondDepth ? 1 : 0);
  }

  inline function depthOf(sprite:FlxSprite):Float
  {
    return sprite != null && depths.exists(sprite) ? depths.get(sprite) : 0;
  }

  function measure(strumline:Strumline):Void
  {
    geometry.screenWidth = FlxG.width;
    geometry.screenHeight = FlxG.height;
    geometry.downscroll = strumline.isDownscroll;
    geometry.laneSize = Strumline.NOTE_SPACING * strumline.strumlineScale.x;

    for (lane in 0...ModchartData.KEY_COUNT)
    {
      var receptor = strumline.strumlineNotes.members[lane];
      if (receptor == null) continue;
      geometry.laneCenterX[lane] = visualCenterX(receptor);
      geometry.laneCenterY[lane] = visualCenterY(receptor);
    }
  }

  /**
   * Where the middle of the graphic lands. Unlike the hitbox, this does not change when the touch
   * controls widen the receptors or an animation changes its frame size.
   */
  static inline function visualCenterX(sprite:FlxSprite):Float
  {
    return sprite.x - sprite.offset.x + sprite.origin.x;
  }

  static inline function visualCenterY(sprite:FlxSprite):Float
  {
    return sprite.y - sprite.offset.y + sprite.origin.y;
  }

  /**
   * `Conductor.getTimeInSteps` stops at 0, which would freeze the modchart during the countdown, so
   * earlier times are extended at the starting tempo.
   */
  public static function beatAt(conductor:Conductor, time:Float):Float
  {
    var steps:Float = 0;
    if (time >= 0) steps = conductor.getTimeInSteps(time);
    else
      steps = time / (conductor.getStepTimeInMs(1) - conductor.getStepTimeInMs(0));

    return steps / Constants.STEPS_PER_BEAT;
  }
}

private class SavedSprite
{
  var sprite:Null<FlxSprite> = null;
  var x:Float = 0;
  var y:Float = 0;
  var angle:Float = 0;
  var scaleX:Float = 1;
  var scaleY:Float = 1;
  var alpha:Float = 1;

  public function new() {}

  public function capture(target:FlxSprite):Void
  {
    sprite = target;
    x = target.x;
    y = target.y;
    angle = target.angle;
    scaleX = target.scale.x;
    scaleY = target.scale.y;
    alpha = target.alpha;
  }

  public function restore():Void
  {
    if (sprite == null) return;
    sprite.x = x;
    sprite.y = y;
    sprite.angle = angle;
    sprite.scale.set(scaleX, scaleY);
    sprite.alpha = alpha;
    sprite = null;
  }
}

/**
 * Swaps a hold trail's mesh for a bent one while it is drawn. The trail's own buffers are not
 * written to.
 */
@:access(funkin.play.notes.SustainTrail)
private class BentHold
{
  var hold:Null<SustainTrail> = null;
  var bentVertices:DrawData<Float> = new DrawData<Float>();
  var bentUvs:DrawData<Float> = new DrawData<Float>();
  var bentIndices:DrawData<Int> = new DrawData<Int>();

  var vertices:DrawData<Float>;
  var uvs:DrawData<Float>;
  var indices:DrawData<Int>;
  var vertexColors:Null<DrawData<Int>> = null;
  var minX:Float = 0;
  var minY:Float = 0;
  var maxX:Float = 0;
  var maxY:Float = 0;

  public function new() {}

  public function apply(target:SustainTrail, mesh:ModchartHoldMesh):Void
  {
    hold = target;
    vertices = target.vertices;
    uvs = target.uvtData;
    indices = target.indices;
    vertexColors = target.vertexColors;
    minX = target.meshMinX;
    minY = target.meshMinY;
    maxX = target.meshMaxX;
    maxY = target.meshMaxY;

    bentVertices.length = mesh.vertices.length;
    for (i in 0...mesh.vertices.length)
      bentVertices[i] = mesh.vertices[i];
    bentUvs.length = mesh.uvs.length;
    for (i in 0...mesh.uvs.length)
      bentUvs[i] = mesh.uvs[i];
    bentIndices.length = mesh.indices.length;
    for (i in 0...mesh.indices.length)
      bentIndices[i] = mesh.indices[i];

    target.vertices = bentVertices;
    target.uvtData = bentUvs;
    target.indices = bentIndices;
    target.vertexColors = null;
    target.meshMinX = mesh.minX;
    target.meshMinY = mesh.minY;
    target.meshMaxX = mesh.maxX;
    target.meshMaxY = mesh.maxY;
    target.customVertexData = true;
  }

  public function restore():Void
  {
    if (hold == null) return;
    hold.vertices = vertices;
    hold.uvtData = uvs;
    hold.indices = indices;
    hold.vertexColors = vertexColors;
    hold.meshMinX = minX;
    hold.meshMinY = minY;
    hold.meshMaxX = maxX;
    hold.meshMaxY = maxY;
    hold.customVertexData = false;
    hold = null;
  }
}

private class SavedOrder
{
  var members:Array<FlxSprite>;
  var order:Array<FlxSprite>;

  public function new(members:Array<FlxSprite>)
  {
    this.members = members;
    this.order = members.copy();
  }

  public function restore():Void
  {
    for (index => sprite in order)
      members[index] = sprite;
  }
}
