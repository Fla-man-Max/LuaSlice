package funkin.graphics.shaders;

import flixel.system.FlxAssets.FlxShader;

class DescriptionBoxShader extends FlxShader
{
  public var seconds(default, set):Float = 0;
  public var heightPixels(default, set):Float = 100;

  function set_seconds(value:Float):Float
  {
    seconds = value;
    time.value = [value];
    return value;
  }

  function set_heightPixels(value:Float):Float
  {
    heightPixels = value;
    boxHeight.value = [value];
    return value;
  }

  @:glFragmentSource('
    #pragma header

    uniform float time;
    uniform float boxHeight;

    void main()
    {
      vec2 uv = openfl_TextureCoordv;

      float edgeDistance = min(uv.y, 1.0 - uv.y) * boxHeight;
      float fade = smoothstep(0.0, 18.0, edgeDistance);

      float stripes = sin(uv.x * 70.0 + uv.y * 9.0 - time * 1.6) * 0.5 + 0.5;
      float glow = sin(uv.x * 6.0 + time * 0.7) * 0.5 + 0.5;

      vec4 base = flixel_texture2D(bitmap, uv);
      vec3 color = base.a > 0.0 ? base.rgb / base.a : base.rgb;
      color += vec3(0.04, 0.025, 0.055) * stripes + vec3(0.03, 0.015, 0.04) * glow;

      float alpha = base.a * fade;
      gl_FragColor = vec4(color * alpha, alpha);
    }
  ')
  public function new()
  {
    super();
    time.value = [0.0];
    boxHeight.value = [100.0];
  }
}
