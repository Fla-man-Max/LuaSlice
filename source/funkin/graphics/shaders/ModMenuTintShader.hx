package funkin.graphics.shaders;

import flixel.addons.display.FlxRuntimeShader;
import flixel.util.FlxColor;

class ModMenuTintShader extends FlxRuntimeShader
{
  static final FRAGMENT:String = '
    #pragma header

    uniform vec3 _color;
    uniform float _amount;

    void main()
    {
      vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
      if (color.a <= 0.0)
      {
        gl_FragColor = color;
        return;
      }

      vec3 src = color.rgb / color.a;
      float l = dot(src, vec3(0.299, 0.587, 0.114));
      vec3 tinted = _color * clamp(l * 2.0, 0.0, 1.0);
      gl_FragColor = vec4(mix(src, tinted, _amount) * color.a, color.a);
    }
  ';

  public function new()
  {
    super(FRAGMENT);
    setColor(FlxColor.WHITE);
    setAmount(0);
  }

  public function setColor(color:FlxColor):Void
  {
    setFloatArray('_color', [color.redFloat, color.greenFloat, color.blueFloat]);
  }

  public function setAmount(amount:Float):Void
  {
    setFloat('_amount', amount);
  }
}
