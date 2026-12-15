shader_type canvas_item;
render_mode unshaded;

// The creatures as they are at home (#478): the game's own sprites (palette
// index-encoded, near-black silhouettes with warm eyes), drawn in one body
// ramp with a light rim on the side the light comes from, and their own eyes.

uniform vec4 body : source_color = vec4(0.05, 0.04, 0.10, 1.0);
uniform vec4 lift : source_color = vec4(0.20, 0.12, 0.30, 1.0);
uniform vec4 rim : source_color = vec4(0.75, 0.38, 0.48, 1.0);
uniform vec4 eye : source_color = vec4(1.0, 0.70, 0.34, 1.0);
uniform sampler2D palette : source_color, filter_nearest;
uniform vec2 rim_dir = vec2(1.0, -1.0);
uniform float glow = 0.0;          // 0..1: lit from inside (the song)
uniform vec4 glow_col : source_color = vec4(1.0, 0.86, 0.55, 1.0);
uniform float fade = 1.0;

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	if (t.a < 0.5) { discard; }
	vec3 p = texture(palette, vec2(0.5 / 32.0 + t.r, 0.5 / 13.0 + t.b * 12.0 / 12.0)).rgb;
	float lum = dot(p, vec3(0.3, 0.55, 0.15));
	float warm = p.r - p.b;
	vec2 d = rim_dir * TEXTURE_PIXEL_SIZE;
	float edge = 1.0 - max(texture(TEXTURE, UV + vec2(d.x, 0.0)).a * texture(TEXTURE, UV + vec2(0.0, d.y)).a, 0.0);
	vec3 c = mix(body.rgb, lift.rgb, clamp(lum * 2.6, 0.0, 1.0));
	c = mix(c, rim.rgb, step(0.5, edge) * 0.8);
	// the eyes and lamps in the sprites are the only warm bright pixels
	float e = step(0.30, warm) * step(0.28, lum);
	c = mix(c, eye.rgb, e);
	c = mix(c, vec3(0.50, 0.22, 0.20), glow * 0.42);
	c = mix(c, glow_col.rgb, glow * max(e, step(0.5, edge)));
	COLOR = vec4(c, fade * COLOR.a);
}
