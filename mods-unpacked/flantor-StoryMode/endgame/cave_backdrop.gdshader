shader_type canvas_item;
render_mode unshaded;

// The deep-cave backdrop behind the lava ocean (#391, endgame/cave_backdrop.gd).
// Three layers of generated pixel art (art/tools/make_backdrop_art.py), drawn
// as two rects: the back one (far + mid) under the far ship, the front one
// (near) over it. Every fragment samples its world pixel, so the art stays
// crisp at any zoom.
//
// No parallax (#414: the user found the backdrop sliding against the rock
// annoying): every layer is fixed to the world and scrolls 1:1 with the play
// area, in every view. The layers repeat every tex_size.x px.
// Life: the far tentacles sway a pixel or two, the lava pockets pulse, the
// lava falls run, all on `clock`: < 0 runs them on the shader's TIME (#414,
// animated again), >= 0 pins them at that time (#400 had them still).

uniform sampler2D far_tex : filter_nearest, repeat_enable;
uniform sampler2D mid_tex : filter_nearest, repeat_enable;
uniform sampler2D near_tex : filter_nearest, repeat_enable;
uniform int layer = 0;                 // 0 back (far + mid), 1 front (near)
uniform vec2 origin = vec2(0.0);       // world position of texture px (0, 0)
uniform vec2 tex_size = vec2(1024.0, 224.0);
uniform float hz = 110.0;              // texture rows: the far horizon,
uniform float ll = 144.0;              // the near lava's surface
uniform float top_fade = 26.0;
uniform float far_stop = 1.0;
uniform float sway_px = 2.0;
uniform float sway_speed = 0.45;
uniform float pulse = 0.32;
uniform float fall_speed = 16.0;
uniform float clock = -1.0;            // the life's time: < 0 TIME (animated), >= 0 pinned there
uniform float alpha = 1.0;             // the fade-in once seen
uniform float dim = 0.0;               // 0..1 toward the dark (the drained ocean)

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bayer(vec2 p) {
	int bx = int(floor(p.x)) & 1;
	int by = int(floor(p.y)) & 1;
	return bx == 0 ? (by == 0 ? 0.0 : 0.75) : (by == 0 ? 0.5 : 0.25);
}

vec4 tex_at(sampler2D t, float x, float y) {
	vec2 uv = vec2((mod(floor(x), tex_size.x) + 0.5) / tex_size.x, (clamp(floor(y), 0.0, tex_size.y - 1.0) + 0.5) / tex_size.y);
	return textureLod(t, uv, 0.0);
}

bool is_lava(vec3 c) {
	return c.r > 0.75 && c.b < 0.35 && c.g < 0.85;
}

float now() {
	return clock >= 0.0 ? clock : TIME;
}

float throb(vec2 tp) {
	return 1.0 + pulse * sin(now() * 1.7 + hash(floor(tp / 8.0)) * 6.283);
}

void fragment() {
	vec2 wp = floor(world) + 0.5;
	vec2 tp = wp - origin;
	float ty = tp.y;
	float b = bayer(wp);
	float a = alpha * clamp(ty / top_fade, 0.0, 1.0);
	vec3 c;
	if (layer == 0) {
		// The far layers stop just under the near lava, behind the shore.
		float stop = 1.0 - clamp((ty - (ll + far_stop)) / 4.0, 0.0, 1.0);
		a *= stop;
		float fx = tp.x;
		vec4 f = tex_at(far_tex, fx, ty);
		c = f.rgb;
		if (f.a < 0.4) {
			// A lava fall: bright runs going down.
			float ph = fract((ty - now() * fall_speed + hash(vec2(floor(fx / 4.0), 3.0)) * 9.0) / 9.0);
			c *= ph < 0.3 ? 1.3 : (ph < 0.55 ? 1.0 : 0.82);
		} else if (f.a < 0.75) {
			c *= throb(vec2(fx, ty));
		}
		// The giant tentacles far back, swaying more toward their tops.
		float mx = tp.x;
		float up = clamp((hz - ty) / 70.0, 0.0, 1.0);
		float sway = floor(sway_px * up * sin(now() * sway_speed + mx * 0.006 + ty * 0.02) + 0.5);
		vec4 m = tex_at(mid_tex, mx + sway, ty);
		if (m.a > 0.5) {
			c = m.rgb;
			if (is_lava(c)) {
				c *= throb(vec2(mx, ty));
			}
		}
	} else {
		vec4 n = tex_at(near_tex, tp.x, ty);
		if (n.a < 0.5) {
			discard;
		}
		c = n.rgb;
		if (is_lava(c)) {
			c *= throb(tp);
		}
	}
	if (b >= a) {
		discard;
	}
	c *= 1.0 - dim;
	COLOR = vec4(c, 1.0);
}
