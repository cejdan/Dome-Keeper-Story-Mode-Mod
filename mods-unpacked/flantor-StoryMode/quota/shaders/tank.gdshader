shader_type canvas_item;
render_mode unshaded;

// Inside a cloning tank (#486, quota/scene_station.gd), one scene pixel per
// step. Behind the clone (`front` false): the liquid lit from the cap and the
// plinth, light rippling through it, rays from above, bubbles rising at the
// back, the surface. In front (`front` true): the bubbles nearer the glass,
// a haze over what floats in it, the glass's streaks of light, drops running
// down the glass once it is drained, and the flash when a clone is done.

uniform vec2 px = vec2(36.0, 84.0);       // the rect's size in pixels
uniform float clock = 0.0;
uniform float level = 4.0;                // the liquid's top, px from the rect's top
uniform bool front = false;
uniform float seed = 0.0;
uniform float glow = 1.0;                 // the tank's light, 0 off
uniform float flash = 0.0;                // the clone done: a pulse of white
uniform float stir = 0.0;                 // draining: the liquid churns
uniform float halo_y = 42.0;              // the clone's middle, px from the top: the light round it
uniform vec4 deep : source_color = vec4(0.020, 0.115, 0.100, 1.0);
uniform vec4 mid : source_color = vec4(0.070, 0.330, 0.270, 1.0);
uniform vec4 lit : source_color = vec4(0.230, 0.700, 0.560, 1.0);
uniform vec4 hi : source_color = vec4(0.620, 1.000, 0.880, 1.0);

const float B[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float hash(float n) {
	return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453);
}

// A bubble's distance from pixel p: column k of n, `big` for the near ones.
float bubble(vec2 p, float k, float surf, float speed, float r) {
	float h0 = hash(k + 1.0);
	float h1 = hash(k * 3.1 + 7.0);
	float span = max(1.0, px.y - surf);
	float y = px.y - 2.0 - fract(clock * speed / span + h1) * span;
	float x = 3.0 + h0 * (px.x - 6.0) + sin(clock * (1.4 + h1) + k) * 1.2;
	if (y < surf + 1.0) {
		return 99.0;
	}
	vec2 d = abs(p - floor(vec2(x, y)));
	return max(d.x, d.y) <= r ? max(d.x, d.y) : 99.0;
}

void fragment() {
	vec2 p = floor(UV * px);
	float th = B[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))] / 16.0;
	float surf = floor(level + sin(p.x * 0.55 + clock * 2.6) * (0.6 + stir * 1.4) + sin(p.x * 0.21 - clock * 1.3) * 0.5 * (1.0 + stir));
	float under = step(surf, p.y);
	float xc = abs((p.x + 0.5) / px.x - 0.5) * 2.0;
	if (!front) {
		vec3 col;
		if (under < 0.5) {
			// the empty glass: dark, a faint shine from the cap
			float a = 0.06 * (1.0 - p.y / px.y) * glow;
			col = vec3(0.020, 0.032, 0.045) + vec3(0.30, 0.65, 0.60) * a;
		} else {
			float d = clamp((p.y - surf) / max(1.0, px.y - surf), 0.0, 1.0);
			// lit from the cap (top) and the plinth (bottom), a little more in the middle
			float l = 0.16 + 0.20 * (1.0 - d) + 0.22 * smoothstep(0.8, 1.0, d) + 0.10 * pow(1.0 - xc, 1.6);
			// light rippling through it, slow and wide
			float c1 = sin(p.x * 0.36 + clock * 0.8 + sin(p.y * 0.11 + clock * 0.5) * 2.0);
			float c2 = sin(p.y * 0.16 - clock * 0.7 + p.x * 0.09 + sin(p.x * 0.23 - clock * 0.6) * 1.2);
			float caus = smoothstep(0.62, 1.0, c1 * c2 + 0.3);
			l += caus * (0.16 - d * 0.08);
			// rays down from the cap
			float ray = pow(max(0.0, sin(p.x * 0.5 + sin(clock * 0.3 + seed) * 2.0 + p.y * 0.04)), 12.0) * (1.0 - d) * 0.22;
			l += ray;
			// the light round the clone, so it stands out of the liquid
			vec2 hd = (p - vec2(px.x * 0.5, halo_y)) / vec2(15.0, 19.0);
			l += 0.42 * exp(-dot(hd, hd) * 1.6);
			l *= glow;
			l += stir * 0.12 * sin(p.y * 0.9 + clock * 9.0 + p.x);
			l = clamp(l, 0.0, 1.2);
			// in steps, dithered
			float q = floor(l * 6.0 + th) / 6.0;
			col = q < 0.34 ? mix(deep.rgb, mid.rgb, q / 0.34) : (q < 0.8 ? mix(mid.rgb, lit.rgb, (q - 0.34) / 0.46) : mix(lit.rgb, hi.rgb, min(1.0, (q - 0.8) / 0.4)));
			// the surface: a bright line, a darker one under it
			if (p.y == surf) {
				col = mix(col, hi.rgb, 0.8 * glow);
			} else if (p.y == surf + 1.0) {
				col = mix(col, lit.rgb, 0.4 * glow);
			}
			// the small bubbles at the back
			for (float k = 0.0; k < 7.0; k += 1.0) {
				if (bubble(p, k, surf, 7.0 + hash(k + 20.0) * 9.0, 0.0) < 0.5) {
					col = mix(col, hi.rgb, 0.55);
				}
			}
		}
		COLOR = vec4(col, 1.0);
	} else {
		vec4 o = vec4(0.0);
		if (under > 0.5) {
			// the haze over what floats in it, thicker toward the bottom
			float d = clamp((p.y - surf) / max(1.0, px.y - surf), 0.0, 1.0);
			o = vec4(lit.rgb, (0.10 + d * 0.12) * glow);
			// the near bubbles: bigger, a light in their top corner
			for (float k = 10.0; k < 15.0 + stir * 10.0; k += 1.0) {
				float b = bubble(p, k, surf, 12.0 + hash(k + 40.0) * 12.0 + stir * 30.0, 1.0);
				if (b < 1.5) {
					o = vec4(b < 0.5 ? hi.rgb : lit.rgb, b < 0.5 ? 0.85 : 0.55);
				}
			}
		} else if (level > 2.0) {
			// drained: drops running down the glass
			for (float k = 0.0; k < 5.0; k += 1.0) {
				float x = 2.0 + floor(hash(k + 60.0) * (px.x - 4.0));
				float y = fract(clock * (0.05 + hash(k + 70.0) * 0.08) + hash(k + 80.0)) * surf;
				if (p.x == x && p.y <= y && p.y > y - 3.0) {
					o = vec4(hi.rgb, 0.35 * (1.0 - (y - p.y) / 3.0));
				}
			}
		}
		// the glass: streaks of light down its left side, a faint one at the right
		if (p.x == 2.0) {
			o = mix(o, vec4(1.0, 1.0, 1.0, 0.22), 0.7);
		} else if (p.x == 4.0 && mod(p.y + floor(clock * 2.0), 9.0) < 6.0) {
			o = mix(o, vec4(1.0, 1.0, 1.0, 0.12), 0.7);
		} else if (p.x == px.x - 3.0) {
			o = mix(o, vec4(0.8, 1.0, 1.0, 0.08), 0.7);
		}
		// done: a pulse of light filling it
		if (flash > 0.0) {
			float f = flash * (0.55 + 0.45 * (1.0 - xc));
			f = floor(f * 5.0 + th) / 5.0;
			o = vec4(mix(o.rgb, vec3(0.92, 1.0, 0.97), f), max(o.a, f));
		}
		COLOR = o;
	}
}
