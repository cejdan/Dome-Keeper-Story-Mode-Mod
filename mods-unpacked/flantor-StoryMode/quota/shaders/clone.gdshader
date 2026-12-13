shader_type canvas_item;
render_mode unshaded;

// A clone in its tank (#486, quota/scene_station.gd), on a CanvasGroup round
// its keeper puppet: what is built (under the build line) solid, tinted by
// the liquid; the build line itself burning white; what isn't built yet a
// hologram of the whole keeper, outline and scanlines, flickering. Run
// backwards by the cleanup robot's beam: the line comes down from the head, burning,
// and the hologram of what was there fades (ghost).

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float cut = 0.0;                  // the build line, in view pixels from the top
uniform float view_h = 240.0;
uniform float view_w = 427.0;
uniform float clock = 0.0;
uniform float wet = 0.35;                 // how much the liquid tints what is built
uniform float done = 0.0;                 // 1: whole, no line, no hologram
uniform float seed = 0.0;
uniform vec4 holo : source_color = vec4(0.78, 1.0, 1.0, 1.0);
uniform vec4 tint : source_color = vec4(0.55, 1.0, 0.82, 1.0);
uniform vec4 line_col : source_color = vec4(0.95, 1.0, 1.0, 1.0);
uniform float ghost = 1.0;                // the hologram's strength

float hash(float n) {
	return fract(sin(n * 91.7 + seed * 17.3) * 43758.5453);
}

float alpha_at(vec2 uv) {
	return textureLod(screen_texture, uv, 0.0).a;
}

void fragment() {
	vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0);
	if (c.a > 0.0001) {
		c.rgb /= c.a;
	}
	float y = floor(SCREEN_UV.y * view_h);
	float x = floor(SCREEN_UV.x * view_w);
	vec2 e = SCREEN_PIXEL_SIZE;
	float nb = max(max(alpha_at(SCREEN_UV + vec2(e.x, 0.0)), alpha_at(SCREEN_UV - vec2(e.x, 0.0))), max(alpha_at(SCREEN_UV + vec2(0.0, e.y)), alpha_at(SCREEN_UV - vec2(0.0, e.y))));
	float nmin = min(min(alpha_at(SCREEN_UV + vec2(e.x, 0.0)), alpha_at(SCREEN_UV - vec2(e.x, 0.0))), min(alpha_at(SCREEN_UV + vec2(0.0, e.y)), alpha_at(SCREEN_UV - vec2(0.0, e.y))));
	bool inside = c.a > 0.5;
	vec3 built = mix(c.rgb, c.rgb * tint.rgb, wet);
	if (done >= 1.0) {
		COLOR = vec4(built, c.a * COLOR.a);
	} else {
		// the line is not quite level: each column a little apart
		float line = cut + floor((hash(x) - 0.5) * 1.6 + 0.5);
		float d = y - line;
		if (d > 0.0) {
			// built
			if (inside) {
				vec3 col = built;
				if (d < 4.0) {
					col = mix(col, mix(vec3(0.85, 1.0, 0.98), line_col.rgb, 0.8), 0.55 * (1.0 - d / 4.0));
				}
				COLOR = vec4(col, c.a * COLOR.a);
			} else {
				COLOR = vec4(0.0);
			}
		} else if (d > -1.0) {
			// the build line, a pixel past the outline either side
			float a = inside ? 1.0 : (nb > 0.5 ? 0.85 : 0.0);
			COLOR = vec4(line_col.rgb, a * COLOR.a);
		} else {
			// not yet: the hologram
			float fl = 0.8 + 0.2 * sin(clock * 23.0 + y * 0.7) * step(0.82, hash(floor(clock * 9.0)));
			float scan = mod(y + floor(clock * 6.0), 3.0) < 1.0 ? 1.0 : 0.45;
			float a = 0.0;
			if (inside) {
				a = nmin < 0.5 ? 1.0 : 0.30 * scan;
			} else if (nb > 0.5) {
				a = 0.45;
			}
			// rows dropping out now and then
			if (hash(y + floor(clock * 14.0) * 7.0) < 0.05) {
				a *= 0.2;
			}
			COLOR = vec4(holo.rgb, a * fl * ghost * COLOR.a);
		}
	}
}
