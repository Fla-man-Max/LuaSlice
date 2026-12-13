package funkin.ui.debug.modchart;

#if (FEATURE_HAXEUI && desktop)
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import luaslice.modchart.ModchartData;
import luaslice.modchart.ModchartData.ModchartEvent;
import luaslice.modchart.ModchartMod;
import luaslice.modchart.ModchartTimelineView;

/**
 * Draws the timeline described by a `ModchartTimelineView`: a ruler, one row per modifier, a block
 * per event and the playhead. It draws only; the editor handles the mouse.
 */
class ModchartEditorTimeline extends FlxGroup
{
  public static inline var LABEL_WIDTH:Int = 70;
  public static inline var RULER_HEIGHT:Int = 20;

  static final BOTH_COLOR:FlxColor = 0xFF4FA3FF;
  static final PLAYER_COLOR:FlxColor = 0xFF45C46B;
  static final OPPONENT_COLOR:FlxColor = 0xFFE0705A;
  static final SELECTED_COLOR:FlxColor = 0xFFFFD84A;

  public final view:ModchartTimelineView = new ModchartTimelineView();

  var left:Float;
  var top:Float;
  var fullWidth:Float;

  var gridLines:FlxTypedGroup<FlxSprite> = new FlxTypedGroup();
  var blocks:FlxTypedGroup<FlxSprite> = new FlxTypedGroup();
  var blockLabels:FlxTypedGroup<FlxText> = new FlxTypedGroup();
  var beatLabels:FlxTypedGroup<FlxText> = new FlxTypedGroup();
  var activeRow:FlxSprite;
  var playhead:FlxSprite;

  public function new(left:Float, top:Float, fullWidth:Float)
  {
    super();

    this.left = left;
    this.top = top;
    this.fullWidth = fullWidth;

    view.x = left + LABEL_WIDTH;
    view.y = top + RULER_HEIGHT;
    view.width = fullWidth - LABEL_WIDTH;

    add(rectangle(left, top, fullWidth, RULER_HEIGHT + view.height, 0xFF17171F));
    for (row in 0...ModchartMod.COUNT)
    {
      if (row % 2 == 0) add(rectangle(left, view.rowY(row), fullWidth, view.rowHeight, 0xFF20202B));
    }

    activeRow = rectangle(left, view.rowY(0), fullWidth, view.rowHeight, 0x30FFFFFF);
    add(activeRow);
    add(gridLines);
    add(blocks);
    add(blockLabels);
    add(beatLabels);

    // Drawn over anything that scrolled past the left edge.
    add(rectangle(left, top, LABEL_WIDTH, RULER_HEIGHT + view.height, 0xFF121218));
    for (row in 0...ModchartMod.COUNT)
    {
      var name:FlxText = new FlxText(left + 6, view.rowY(row) + 1, LABEL_WIDTH - 8, ModchartMod.NAMES[row], 11);
      name.scrollFactor.set();
      add(name);
    }

    playhead = rectangle(view.x, top, 2, RULER_HEIGHT + view.height, 0xFFFF4D6D);
    add(playhead);
  }

  /**
   * @return Whether a point is on the timeline, including the ruler and the row names.
   */
  public function contains(positionX:Float, positionY:Float):Bool
  {
    return positionX >= left && positionX < left + fullWidth && positionY >= top && positionY < view.y + view.height;
  }

  public function isOnRuler(positionX:Float, positionY:Float):Bool
  {
    return positionX >= view.x && positionX < left + fullWidth && positionY >= top && positionY < view.y;
  }

  public function refreshTimeline(events:Array<ModchartEvent>, selection:Array<ModchartEvent>, activeMod:Int, playheadBeat:Float):Void
  {
    gridLines.forEach(sprite -> sprite.kill());
    blocks.forEach(sprite -> sprite.kill());
    blockLabels.forEach(text -> text.kill());
    beatLabels.forEach(text -> text.kill());

    activeRow.y = view.rowY(activeMod);

    var right:Float = view.x + view.width;
    var lastBeat:Float = view.xToBeat(right);

    // Quarter lines when there is room for them, and fewer numbers when zoomed out.
    var step:Float = view.pixelsPerBeat >= 96 ? 0.25 : 1;
    var numberEvery:Int = view.pixelsPerBeat >= 40 ? 1 : (view.pixelsPerBeat >= 16 ? 4 : 16);
    var beat:Float = Math.fceil(view.scrollBeat / step) * step;
    while (beat <= lastBeat)
    {
      var position:Float = view.beatToX(beat);
      var isBeat:Bool = beat == Math.ffloor(beat);
      var isMeasure:Bool = isBeat && Std.int(beat) % 4 == 0;
      if (view.pixelsPerBeat >= 14 || isMeasure)
      {
        line(position, view.y, 1, view.height, isMeasure ? 0x66FFFFFF : (isBeat ? 0x30FFFFFF : 0x14FFFFFF));
      }
      if (isBeat && Std.int(beat) % numberEvery == 0)
      {
        var number:FlxText = beatLabels.recycle(FlxText, createText);
        place(number, position + 2, top + 3, Std.string(Std.int(beat)), FlxColor.WHITE);
      }
      beat += step;
    }

    // Events that start together on a row cover each other, so they share one label.
    var stacked:Map<String, Int> = [];
    for (event in events)
    {
      var key:String = stackKey(event);
      stacked.set(key, (stacked.get(key) ?? 0) + 1);
    }
    var labelled:Map<String, Bool> = [];

    for (event in events)
    {
      var blockLeft:Float = view.blockX(event);
      var blockRight:Float = blockLeft + view.blockWidth(event);
      if (blockRight < view.x || blockLeft > right) continue;

      var shownLeft:Float = Math.max(view.x, blockLeft);
      var shownRight:Float = Math.min(right, blockRight);
      var isSelected:Bool = selection.indexOf(event) >= 0;
      var color:FlxColor = isSelected ? SELECTED_COLOR : colorOf(event);

      var block:FlxSprite = blocks.recycle(FlxSprite, createRectangle);
      var rowTop:Float = view.rowY((event.mod : Int));
      stretch(block, shownLeft, rowTop + 2, Math.max(1, shownRight - shownLeft), view.rowHeight - 4, color);
      block.alpha = event.duration > 0 ? 0.75 : 1;

      var key:String = stackKey(event);
      if (shownRight - shownLeft >= 30 && !labelled.exists(key))
      {
        labelled.set(key, true);
        var count:Int = stacked.get(key) ?? 1;
        var text:String = Std.string(Math.fround(event.value * 100) / 100);
        if (event.lane != ModchartData.ALL_LANES) text += ' L${event.lane}';
        if (count > 1) text = '$count events';
        var label:FlxText = blockLabels.recycle(FlxText, createText);
        place(label, shownLeft + 2, rowTop + 2, text, FlxColor.BLACK);
      }
    }

    var playheadX:Float = view.beatToX(playheadBeat);
    playhead.visible = playheadX >= view.x && playheadX <= right;
    playhead.x = playheadX - 1;
  }

  static function stackKey(event:ModchartEvent):String
  {
    return '${(event.mod : Int)}@${event.beat}';
  }

  static function colorOf(event:ModchartEvent):FlxColor
  {
    return switch (event.strumline)
    {
      case ModchartData.PLAYER: PLAYER_COLOR;
      case ModchartData.OPPONENT: OPPONENT_COLOR;
      default: BOTH_COLOR;
    }
  }

  function line(positionX:Float, positionY:Float, width:Float, height:Float, color:FlxColor):Void
  {
    if (positionX < view.x) return;
    var sprite:FlxSprite = gridLines.recycle(FlxSprite, createRectangle);
    stretch(sprite, positionX, positionY, width, height, color);
  }

  static function createRectangle():FlxSprite
  {
    var sprite:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
    sprite.origin.set(0, 0);
    sprite.scrollFactor.set();
    return sprite;
  }

  /**
   * Sizes a one pixel sprite into a rectangle.
   */
  static function stretch(sprite:FlxSprite, positionX:Float, positionY:Float, width:Float, height:Float, color:FlxColor):Void
  {
    sprite.setPosition(positionX, positionY);
    sprite.scale.set(width, height);
    sprite.color = color.to24Bit();
    sprite.alpha = color.alphaFloat;
  }

  static function rectangle(positionX:Float, positionY:Float, width:Float, height:Float, color:FlxColor):FlxSprite
  {
    var sprite:FlxSprite = createRectangle();
    stretch(sprite, positionX, positionY, width, height, color);
    return sprite;
  }

  static function createText():FlxText
  {
    var text:FlxText = new FlxText(0, 0, 0, '', 10);
    text.scrollFactor.set();
    return text;
  }

  static function place(label:FlxText, positionX:Float, positionY:Float, text:String, color:FlxColor):Void
  {
    label.setPosition(positionX, positionY);
    // Setting either redraws the text, so only do it when it changed.
    if (label.text != text) label.text = text;
    if (label.color != color) label.color = color;
  }
}
#end
