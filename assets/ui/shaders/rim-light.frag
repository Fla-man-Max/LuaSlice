#pragma header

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
