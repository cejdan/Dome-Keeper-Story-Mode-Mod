shader_type canvas_item;
render_mode unshaded;

// Cloud rushing past the eye (#478): the flight goes through it and comes out
// over the city. `cover` 0 clear .. 1 nothing but cloud.

uniform float cover = 0.0;
uniform float clock = 0.0;
uniform float px_w = 640.0;
uniform float px_h = 360.0;
uniform vec4 dark : source_color = vec4(0.20, 0.11, 0.33, 1.0);
uniform vec4 mid : source_color = vec4(0.43, 0.23, 0.42, 1.0);
uniform vec4 lit : source_color = vec4(0.94, 0.72, 0.65, 1.0);

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.5 + vn(p * 2.1 + 7.0) * 0.28 + vn(p * 4.3 + 3.0) * 0.15 + vn(p * 8.7) * 0.07; }

const float B[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

void fragment() {
	vec2 p = floor(UV * vec2(px_w, px_h));
	float by = (B[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))] + 0.5) / 16.0;
	vec2 q = p / vec2(150.0, 62.0);
	float a = fbm(q + vec2(clock * 2.6, clock * 0.25));
	float b = fbm(q * 1.8 + vec2(clock * 4.4, -clock * 0.2) + 11.0);
	float n = a * 0.62 + b * 0.38;
	float dens = clamp((n - (1.0 - cover * 1.35)) * 4.5 + cover * cover * 0.6, 0.0, 1.0);
	float v = clamp(n * 1.5 - 0.35 + (0.5 - p.y / px_h) * 0.35, 0.0, 1.0);
	float s = floor(v * 5.0 + by) / 5.0;
	vec3 c = s < 0.5 ? mix(dark.rgb, mid.rgb, s * 2.0) : mix(mid.rgb, lit.rgb, s * 2.0 - 1.0);
	COLOR = vec4(c, step(by * 0.98, dens));
}
