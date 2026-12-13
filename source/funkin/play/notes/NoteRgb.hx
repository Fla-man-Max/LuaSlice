package funkin.play.notes;

import flixel.util.FlxColor;
import funkin.graphics.shaders.NoteRgbShader;
import funkin.play.notes.notestyle.NoteStyle;

class NoteRgb
{
  public static final DEFAULT_BODY:Array<Int> = [0xC24B99, 0x00FFFF, 0x12FA05, 0xF9393F];

  static final DEFAULT_OUTLINE:Array<Int> = [0x3C1F56, 0x1542B7, 0x0A4447, 0x651038];

  static final ANGLES:Array<Float> = [-90, 180, 0, 90];

  static final shaders:Map<String, NoteRgbShader> = [];

  public static function angleFor(direction:Int):Float
  {
    return ANGLES[direction % 4];
  }

  public static function bodyColor(direction:Int):FlxColor
  {
    return opaque(Preferences.getNoteColor(direction % 4));
  }

  public static function outlineColor(direction:Int):FlxColor
  {
    var index:Int = direction % 4;
    var body:Int = Preferences.getNoteColor(index);
    if (body == DEFAULT_BODY[index]) return opaque(DEFAULT_OUTLINE[index]);

    var color:FlxColor = opaque(body);
    return FlxColor.fromRGBFloat(color.redFloat * 0.3, color.greenFloat * 0.3, color.blueFloat * 0.3);
  }

  public static function shaderFor(direction:Int, style:NoteStyle, desaturated:Bool = false):NoteRgbShader
  {
    var index:Int = direction % 4;
    var key:String = '${style.id}:$index:$desaturated';
    var shader:Null<NoteRgbShader> = shaders.get(key);
    if (shader == null)
    {
      shader = new NoteRgbShader(index, opaque(style.getRgbBaseBody()), opaque(style.getRgbBaseOutline()), desaturated ? 0.2 : 1.0);
      shaders.set(key, shader);
    }
    return shader;
  }

  public static function refresh():Void
  {
    for (shader in shaders) shader.refresh();
  }

  static function opaque(rgb:Int):FlxColor
  {
    return FlxColor.fromRGB((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF);
  }
}
