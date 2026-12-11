shader_type canvas_item;
render_mode unshaded;

// The lake (#478): everything above it, upside down, dimmer, with ripples in
// whole pixels and a path of light where the moon stands. Drawn after the
// things it mirrors and under the frame.

uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float clock = 0.0;
uniform float shore = 0.8;         // SCREEN_UV.y of the waterline
uniform float px_h = 360.0;        // the view's height in its own pixels
uniform float px_w = 640.0;
uniform float glow = 0.0;          // the song on the water
uniform float ring_r = -1.0;       // a ring spreading on it, px
uniform float ring_x = 320.0;
uniform vec4 deep : source_color = vec4(0.05, 0.04, 0.13, 1.0);
uniform vec4 tint : source_color = vec4(0.82, 0.74, 1.0, 1.0);

float hash(float n) { return fract(sin(n * 91.7) * 43758.5); }

void fragment() {
	vec2 p = vec2(floor(SCREEN_UV.x * px_w), floor(SCREEN_UV.y * px_h));
	float line = floor(shore * px_h);
	float d = max(0.0, p.y - line);
	float k = d / max(1.0, px_h - line);
	// rows slide against each other, more the nearer they are
	float amp = 0.6 + 5.0 * k;
	float row = floor(d / (1.0 + floor(k * 3.0)));
	float off = round(sin(row * 1.7 + clock * 1.6) * amp * 0.5 + sin(row * 0.53 - clock * 0.9) * amp * 0.5);
	float sy = line - 1.0 - d * (1.0 + 0.25 * k) - abs(round(sin(row * 2.3 + clock * 2.1) * k * 2.0));
	vec3 c = texture(screen, vec2((p.x + off + 0.5) / px_w, (sy + 0.5) / px_h)).rgb;
	c = mix(c * tint.rgb * (0.78 - 0.30 * k), deep.rgb, 0.16 + 0.24 * k);
	// glints: short dashes that come and go
	float g = hash(row * 13.0 + floor((p.x + off) / 7.0) * 3.1 + floor(clock * 1.5 + hash(row) * 4.0));
	c += vec3(0.95, 0.62, 0.70) * step(0.985, g) * (0.10 + 0.25 * k);
	if (ring_r >= 0.0) {
		float e = length(vec2(p.x - ring_x, d * 3.4)) - ring_r;
		c += vec3(1.0, 0.85, 0.55) * smoothstep(5.0, 0.0, abs(e)) * 0.5 * exp(-ring_r / 420.0);
	}
	c += vec3(1.0, 0.80, 0.50) * glow * 0.10;
	if (d < 1.0) { c = mix(c, vec3(0.55, 0.30, 0.48), 0.55); }
	COLOR = vec4(c, 1.0);
}
