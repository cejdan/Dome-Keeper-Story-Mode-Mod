shader_type canvas_item;

// Night coming down over the real surface (#478): multiplied over the level,
// with a pool of light left round the dome, in dithered steps.
render_mode unshaded, blend_mul;
uniform float night = 0.0;
uniform vec4 col : source_color = vec4(0.16, 0.13, 0.36, 1.0);
uniform vec4 warm : source_color = vec4(1.0, 0.90, 0.78, 1.0);
uniform vec2 pool = vec2(0.5, 0.5);       // UV
uniform float pool_r = 130.0;             // pixels
uniform vec2 px = vec2(1600.0, 900.0);

const float B[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 p = floor(UV * px);
	float d = length(p - pool * px) / pool_r;
	float th = B[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))] / 16.0;
	float k = smoothstep(0.30, 1.35, d);
	k = floor(k * 10.0 + th) / 10.0;
	vec3 c = mix(warm.rgb, col.rgb, clamp(k, 0.0, 1.0));
	COLOR = vec4(mix(vec3(1.0), c, night), 1.0);
}
