package funkin.ui.mainmenu;

import flixel.FlxSprite;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;

class MenuSlant extends FlxSprite
{
  static final BASE_WIDTH:Float = 443;
  static final BASE_HEIGHT:Float = 730;
  static final SHAPES:Array<Array<Array<Float>>> = [
    [[0, 0], [378, 0], [233, 730], [0, 730]],
    [[397, 0], [443, 0], [298, 730], [252, 730]]
  ];

  public function new(x:Float = 0, y:Float = 0, width:Int = 443, height:Int = 730, color:FlxColor = FlxColor.BLACK)
  {
    super(x, y);
    makeGraphic(width, height, FlxColor.TRANSPARENT, true);
    var scaleX:Float = width / BASE_WIDTH;
    var scaleY:Float = height / BASE_HEIGHT;
    for (shape in SHAPES)
    {
      var points:Array<FlxPoint> = [for (p in shape) FlxPoint.get(p[0] * scaleX, p[1] * scaleY)];
      FlxSpriteUtil.drawPolygon(this, points, color);
      for (p in points) p.put();
    }
  }
}
