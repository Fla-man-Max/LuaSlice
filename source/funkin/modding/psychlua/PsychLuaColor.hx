package funkin.modding.psychlua;

import flixel.util.FlxColor;

class PsychLuaColor
{
  public static final TRANSPARENT:Int = FlxColor.TRANSPARENT;
  public static final BLACK:Int = FlxColor.BLACK;
  public static final WHITE:Int = FlxColor.WHITE;
  public static final GRAY:Int = FlxColor.GRAY;
  public static final GREEN:Int = FlxColor.GREEN;
  public static final LIME:Int = FlxColor.LIME;
  public static final YELLOW:Int = FlxColor.YELLOW;
  public static final ORANGE:Int = FlxColor.ORANGE;
  public static final RED:Int = FlxColor.RED;
  public static final PURPLE:Int = FlxColor.PURPLE;
  public static final BLUE:Int = FlxColor.BLUE;
  public static final BROWN:Int = FlxColor.BROWN;
  public static final PINK:Int = FlxColor.PINK;
  public static final MAGENTA:Int = FlxColor.MAGENTA;
  public static final CYAN:Int = FlxColor.CYAN;

  public static function fromInt(value:Int):Int return value;
  public static function fromRGB(red:Int, green:Int, blue:Int, alpha:Int = 255):Int return FlxColor.fromRGB(red, green, blue, alpha);
  public static function fromRGBFloat(red:Float, green:Float, blue:Float, alpha:Float = 1):Int return FlxColor.fromRGBFloat(red, green, blue, alpha);
  public static function fromCMYK(cyan:Float, magenta:Float, yellow:Float, black:Float, alpha:Float = 1):Int return FlxColor.fromCMYK(cyan, magenta, yellow, black, alpha);
  public static function fromHSB(hue:Float, saturation:Float, brightness:Float, alpha:Float = 1):Int return FlxColor.fromHSB(hue, saturation, brightness, alpha);
  public static function fromHSL(hue:Float, saturation:Float, lightness:Float, alpha:Float = 1):Int return FlxColor.fromHSL(hue, saturation, lightness, alpha);
  public static function fromString(value:String):Null<Int>
  {
    final color = FlxColor.fromString(value);
    return color == null ? null : cast color;
  }
}
