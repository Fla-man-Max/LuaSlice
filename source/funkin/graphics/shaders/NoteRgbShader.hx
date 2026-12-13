package funkin.graphics.shaders;

import flixel.addons.display.FlxRuntimeShader;
import flixel.util.FlxColor;
import funkin.play.notes.NoteRgb;

class NoteRgbShader extends FlxRuntimeShader
{
  static final FRAGMENT:String = '
    #pragma header

    uniform vec3 _body;
    uniform vec3 _outline;
    uniform float _baseBody;
    uniform float _baseOutline;
    uniform float _baseSat;
    uniform float _sat;

    float luma(vec3 c)
    {
      return dot(c, vec3(0.299, 0.587, 0.114));
    }

    void main()
    {
      vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
      if (color.a <= 0.0)
      {
        gl_FragColor = color;
        return;
      }

      vec3 src = color.rgb / color.a;
      float l = luma(src);
      float outlineLuma = max(_baseOutline, 0.001);
      float bodyLuma = max(_baseBody, outlineLuma + 0.001);

      vec3 result;
      if (l <= outlineLuma) result = _outline * (l / outlineLuma);
      else if (l <= bodyLuma) result = mix(_outline, _body, (l - outlineLuma) / (bodyLuma - outlineLuma));
      else result = mix(_body, vec3(1.0), (l - bodyLuma) / max(1.0 - bodyLuma, 0.001));

      float peak = max(src.r, max(src.g, src.b));
      float low = min(src.r, min(src.g, src.b));
      float chroma = peak > 0.0 ? (peak - low) / peak : 0.0;
      float keep = clamp(chroma / max(_baseSat, 0.001), 0.0, 1.0);
      result = mix(vec3(luma(result)), result, keep * _sat);
      gl_FragColor = vec4(result * color.a, color.a);
    }
  ';

  var direction:Int;
  var baseBody:FlxColor;
  var baseOutline:FlxColor;
  var saturation:Float;

  public function new(direction:Int, baseBody:FlxColor, baseOutline:FlxColor, saturation:Float = 1.0)
  {
    super(FRAGMENT);
    this.direction = direction;
    this.baseBody = baseBody;
    this.baseOutline = baseOutline;
    this.saturation = saturation;
    refresh();
  }

  public function refresh():Void
  {
    var body:FlxColor = NoteRgb.bodyColor(direction);
    var outline:FlxColor = NoteRgb.outlineColor(direction);
    setFloatArray('_body', [body.redFloat, body.greenFloat, body.blueFloat]);
    setFloatArray('_outline', [outline.redFloat, outline.greenFloat, outline.blueFloat]);
    setFloat('_baseBody', luma(baseBody));
    setFloat('_baseOutline', luma(baseOutline));
    setFloat('_baseSat', baseBody.saturation);
    setFloat('_sat', saturation);
  }

  static function luma(c:FlxColor):Float
  {
    return 0.299 * c.redFloat + 0.587 * c.greenFloat + 0.114 * c.blueFloat;
  }
}
