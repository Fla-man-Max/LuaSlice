package funkin.ui.debug.shader;

#if (FEATURE_HAXEUI && (windows || android))
class ShaderTemplates
{
  public static final NAMES:Array<String> = [
    'Bloom',
    'Vignette',
    'RGB separation',
    'Pixelation',
    'Wave distortion',
    'Chromatic aberration',
    'Blur',
    'Glow',
    'Outline',
    'Grayscale',
    'Color adjust',
    'Rim light'
  ];

  public static function fragment(name:String):Null<String>
  {
    return switch (name)
    {
      case 'Bloom': BLOOM;
      case 'Vignette': VIGNETTE;
      case 'RGB separation': RGB_SEPARATION;
      case 'Pixelation': PIXELATION;
      case 'Wave distortion': WAVE;
      case 'Chromatic aberration': CHROMATIC;
      case 'Blur': BLUR;
      case 'Glow': GLOW;
      case 'Outline': OUTLINE;
      case 'Grayscale': GRAYSCALE;
      case 'Color adjust': COLOR_ADJUST;
      case 'Rim light': RIM_LIGHT;
      default: null;
    };
  }

  public static function fileName(name:String):String
  {
    return StringTools.replace(name.toLowerCase(), ' ', '-');
  }

  static final BLOOM:String = '#pragma header

uniform float intensity; // default 1 range 0 3
uniform float threshold; // default 0.6 range 0 1
uniform float radius; // default 2 range 0 8

void main()
{
  vec2 uv = openfl_TextureCoordv;
  vec4 color = flixel_texture2D(bitmap, uv);
  vec2 pixel = radius / openfl_TextureSize;
  vec3 glow = vec3(0.0);
  for (int x = -2; x <= 2; x++)
  {
    for (int y = -2; y <= 2; y++)
    {
      vec4 sampleColor = flixel_texture2D(bitmap, uv + vec2(float(x), float(y)) * pixel);
      float brightness = max(max(sampleColor.r, sampleColor.g), sampleColor.b);
      glow += sampleColor.rgb * max(brightness - threshold, 0.0);
    }
  }
  gl_FragColor = vec4(color.rgb + glow / 25.0 * intensity * 4.0, color.a);
}
';

  static final VIGNETTE:String = '#pragma header

uniform float strength; // default 0.6 range 0 1
uniform float softness; // default 0.5 range 0 1

void main()
{
  vec2 uv = openfl_TextureCoordv;
  vec4 color = flixel_texture2D(bitmap, uv);
  float dist = distance(uv, vec2(0.5));
  float shade = 1.0 - smoothstep(0.25, 0.25 + softness, dist) * strength;
  gl_FragColor = vec4(color.rgb * shade, color.a);
}
';

  static final RGB_SEPARATION:String = '#pragma header

uniform float amount; // default 1 range 0 4

void main()
{
  vec2 uv = openfl_TextureCoordv;
  vec2 offset = vec2(amount * 0.004, 0.0);
  float r = flixel_texture2D(bitmap, uv + offset).r;
  vec4 middle = flixel_texture2D(bitmap, uv);
  float b = flixel_texture2D(bitmap, uv - offset).b;
  gl_FragColor = vec4(r, middle.g, b, middle.a);
}
';

  static final PIXELATION:String = '#pragma header

uniform float pixelSize; // default 2 range 1 16

void main()
{
  vec2 blocks = openfl_TextureSize / max(pixelSize * 4.0, 1.0);
  vec2 uv = floor(openfl_TextureCoordv * blocks) / blocks + 0.5 / blocks;
  gl_FragColor = flixel_texture2D(bitmap, uv);
}
';

  static final WAVE:String = '#pragma header

uniform float iTime;
uniform float amplitude; // default 1 range 0 4
uniform float frequency; // default 1 range 0 4

void main()
{
  vec2 uv = openfl_TextureCoordv;
  uv.x += sin(uv.y * frequency * 12.0 + iTime * 3.0) * amplitude * 0.02;
  gl_FragColor = flixel_texture2D(bitmap, uv);
}
';

  static final CHROMATIC:String = '#pragma header

uniform float strength; // default 1 range 0 4

void main()
{
  vec2 uv = openfl_TextureCoordv;
  vec2 direction = uv - vec2(0.5);
  vec2 offset = direction * length(direction) * strength * 0.1;
  float r = flixel_texture2D(bitmap, uv + offset).r;
  vec4 middle = flixel_texture2D(bitmap, uv);
  float b = flixel_texture2D(bitmap, uv - offset).b;
  gl_FragColor = vec4(r, middle.g, b, middle.a);
}
';

  static final BLUR:String = '#pragma header

uniform float radius; // default 2 range 0 8

void main()
{
  vec2 pixel = radius / openfl_TextureSize;
  vec4 sum = vec4(0.0);
  for (int x = -2; x <= 2; x++)
  {
    for (int y = -2; y <= 2; y++)
    {
      sum += flixel_texture2D(bitmap, openfl_TextureCoordv + vec2(float(x), float(y)) * pixel);
    }
  }
  gl_FragColor = sum / 25.0;
}
';

  static final GLOW:String = '#pragma header

uniform float intensity; // default 1 range 0 3
uniform float size; // default 2 range 0 8
uniform vec3 glowColor; // default 1 0.8 0.3 range 0 1

void main()
{
  vec2 uv = openfl_TextureCoordv;
  vec4 color = flixel_texture2D(bitmap, uv);
  vec2 pixel = size / openfl_TextureSize;
  float spread = 0.0;
  for (int x = -3; x <= 3; x++)
  {
    for (int y = -3; y <= 3; y++)
    {
      spread += flixel_texture2D(bitmap, uv + vec2(float(x), float(y)) * pixel).a;
    }
  }
  float glowAlpha = clamp(spread / 49.0 * intensity, 0.0, 1.0);
  vec3 rgb = color.rgb + glowColor * glowAlpha * (1.0 - color.a);
  gl_FragColor = vec4(rgb, color.a + glowAlpha * (1.0 - color.a));
}
';

  static final OUTLINE:String = '#pragma header

uniform float thickness; // default 1 range 0 6
uniform vec3 outlineColor; // default 1 1 1 range 0 1

void main()
{
  vec2 uv = openfl_TextureCoordv;
  vec4 color = flixel_texture2D(bitmap, uv);
  vec2 pixel = thickness / openfl_TextureSize;
  float neighbor = 0.0;
  for (int x = -1; x <= 1; x++)
  {
    for (int y = -1; y <= 1; y++)
    {
      neighbor = max(neighbor, flixel_texture2D(bitmap, uv + vec2(float(x), float(y)) * pixel).a);
    }
  }
  float edge = neighbor * (1.0 - color.a);
  gl_FragColor = vec4(color.rgb + outlineColor * edge, color.a + edge);
}
';

  static final GRAYSCALE:String = '#pragma header

uniform float amount; // default 1 range 0 1

void main()
{
  vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
  float gray = dot(color.rgb, vec3(0.299, 0.587, 0.114));
  gl_FragColor = vec4(mix(color.rgb, vec3(gray), clamp(amount, 0.0, 1.0)), color.a);
}
';

  static final RIM_LIGHT:String = '#pragma header

uniform float dist; // range 0 60 default 15
uniform float str; // range 0 2 default 1
uniform float thr; // range 0 1 default 0.1
uniform float angle; // range 0 360 default 90
uniform vec3 dropColor; // default 0.87 0.83 1

const vec3 lumaValue = vec3(0.2126, 0.7152, 0.0722);

float luma(vec3 color)
{
  return dot(color, lumaValue);
}

void main()
{
  vec2 uv = openfl_TextureCoordv;
  vec2 px = 1.0 / openfl_TextureSize.xy;
  vec4 color4 = texture2D(bitmap, uv);
  vec3 color3 = color4.a > 0.0 ? color4.rgb / color4.a : color4.rgb;

  float light = luma(color3);
  float intensity = smoothstep(thr - 0.05, thr + 0.05, light);

  float rad = radians(angle);
  vec2 checked = vec2(uv.x + dist * cos(rad) * px.x, uv.y - dist * sin(rad) * px.y);
  float shadowAlpha = 0.0;
  if (checked.x > 0.0 && checked.y > 0.0 && checked.x < 1.0 && checked.y < 1.0)
    shadowAlpha = texture2D(bitmap, checked).a;

  float rim = (str - shadowAlpha * str) * intensity;
  color3 += dropColor * rim;

  gl_FragColor = vec4(color3 * color4.a * openfl_Alphav, color4.a * openfl_Alphav);
}
';

  static final COLOR_ADJUST:String = '#pragma header

uniform float brightness; // default 1 range 0 2
uniform float contrast; // default 1 range 0 2
uniform float saturation; // default 1 range 0 2
uniform vec3 tint; // default 1 1 1 range 0 1

void main()
{
  vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
  vec3 rgb = color.a > 0.0 ? color.rgb / color.a : vec3(0.0);
  rgb *= tint;
  rgb += brightness - 1.0;
  rgb = (rgb - 0.5) * contrast + 0.5;
  float gray = dot(rgb, vec3(0.299, 0.587, 0.114));
  rgb = mix(vec3(gray), rgb, saturation);
  gl_FragColor = vec4(clamp(rgb, 0.0, 1.0) * color.a, color.a);
}
';
}
#end
