shader_type canvas_item;
render_mode unshaded;

// The planet from above (#478): a pixel sphere turning under its night side,
// its cities waking outward from the first one.

uniform sampler2D land : filter_nearest, repeat_enable;
uniform sampler2D lamps : filter_nearest, repeat_enable;
uniform float size = 300.0;        // px across this quad
uniform float turn = 0.0;          // 0..1 of a full turn
uniform float wave = 0.0;          // how far the cities have woken
uniform float clock = 0.0;
uniform float gold = 0.0;
uniform vec3 sun = vec3(0.86, -0.36, -0.10);

const float B[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
const vec3 AMBER = vec3(1.0, 0.70, 0.34);
const vec3 ROSE = vec3(1.0, 0.45, 0.55);
const vec3 TEAL = vec3(0.40, 0.85, 0.95);

void fragment() {
	vec2 px = floor(UV * size) + 0.5;
	float by = (B[int(mod(px.y, 4.0)) * 4 + int(mod(px.x, 4.0))] + 0.5) / 16.0 - 0.5;
	float R = size * 0.46;
	vec2 q = (px - size * 0.5) / R;
	float r2 = dot(q, q);
	if (r2 > 1.0) {
		// a thin shell of air, brightest toward the sun
		float a = (sqrt(r2) - 1.0) * R;
		float side = clamp(dot(normalize(q), normalize(sun.xy)) * 0.6 + 0.4, 0.0, 1.0);
		float g = clamp(1.0 - a / 9.0, 0.0, 1.0);
		float s = floor(g * g * 4.0 + by + 0.5) / 4.0;
		COLOR = vec4(mix(vec3(0.42, 0.22, 0.50), vec3(0.95, 0.62, 0.66), side), s * (0.12 + 0.6 * side));
	} else {
		float z = sqrt(1.0 - r2);
		// tipped a little toward us
		float ct = 0.94, st = 0.34;
		vec3 n = vec3(q.x, q.y * ct - z * st, q.y * st + z * ct);
		vec2 uv = vec2(fract(atan(n.x, n.z) / TAU + 0.5 + turn), 0.5 + asin(clamp(n.y, -1.0, 1.0)) / PI);
		vec3 c = texture(land, uv).rgb;
		float light = dot(vec3(q, z), normalize(sun));
		float day = smoothstep(-0.12, 0.42, light + by * 0.16);
		day = floor(day * 5.0 + 0.5) / 5.0;
		vec3 night = c * vec3(0.16, 0.13, 0.30) + vec3(0.020, 0.014, 0.05);
		vec3 dusk = vec3(0.85, 0.36, 0.36) * smoothstep(0.26, 0.0, abs(light - 0.06)) * 0.20;
		vec3 col = mix(night, c * vec3(1.0, 0.94, 0.92), day) + dusk;
		vec4 l = texture(lamps, uv);
		float on = clamp((wave - l.g) / 0.05, 0.0, 1.0);
		float flash = exp(-max(0.0, wave - l.g) * 7.0) * step(l.g, wave);
		vec3 lc = l.b < 0.5 ? mix(AMBER, ROSE, l.b * 2.0) : mix(ROSE, TEAL, l.b * 2.0 - 1.0);
		lc = mix(lc, vec3(1.0, 0.92, 0.66), max(gold, clamp((l.r - 0.7) * 3.0, 0.0, 1.0) * 0.7));
		float tw = 0.88 + 0.12 * sin(clock * 2.0 + l.g * 211.0);
		col += lc * l.r * on * tw * (1.0 - day * 0.94) * (1.15 + flash * 1.4) * step(0.01, l.a) * (0.35 + 0.65 * z);
		col += vec3(0.60, 0.30, 0.55) * pow(1.0 - z, 3.0) * (0.10 + 0.45 * day);
		COLOR = vec4(col, 1.0);
	}
}
