shader_type canvas_item;
render_mode blend_add, unshaded;

// A layer's lights (#478; art/tools/pact/kit.py writes the maps):
// R how bright, G when it wakes along the waking wave, B its hue, A lit at all.

uniform float wave = 2.0;          // how far the waking has come, 0..1.2 (2: all awake)
uniform float gain = 1.0;
uniform float asleep = 0.0;        // what a light shows before the wave gets there
uniform float gold = 0.0;          // 1: every light turns the song's gold-white
uniform float pulse = 0.0;         // a swell on every light (the song's beat)
uniform float ring = -1.0;         // a ring of brightness passing along G, -1 none
uniform float clock = 0.0;
uniform float flicker = 0.14;
uniform float near_x = -10000.0;   // px in the layer: the keeper walks here
uniform float near_gain = 0.0;

const vec3 AMBER = vec3(1.0, 0.68, 0.32);
const vec3 ROSE = vec3(1.0, 0.42, 0.55);
const vec3 TEAL = vec3(0.40, 0.85, 0.95);

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	float b = m.r;
	float when = m.g;
	float h = m.b;
	// each lamp comes on with a small overshoot as the wave passes it
	float on = clamp((wave - when) / 0.05, 0.0, 1.0);
	float flash = exp(-max(0.0, wave - when) * 9.0) * step(when, wave) * step(wave, 1.6);
	float f = 1.0 + flicker * (sin(clock * (1.3 + h * 2.0) + when * 163.0) * 0.6 + sin(clock * 3.7 + when * 391.0) * 0.4);
	float r = ring >= 0.0 ? exp(-pow((when - ring) * 11.0, 2.0)) : 0.0;
	float near = near_gain * exp(-pow((UV.x / TEXTURE_PIXEL_SIZE.x - near_x) / 70.0, 2.0));
	vec3 c = h < 0.5 ? mix(AMBER, ROSE, h * 2.0) : mix(ROSE, TEAL, h * 2.0 - 1.0);
	c = mix(c, vec3(1.0, 0.90, 0.62), gold);
	float hot = clamp((b - 0.75) * 4.0, 0.0, 1.0);
	c = mix(c, vec3(1.0, 0.95, 0.82), hot * 0.75);
	float power = mix(asleep, 1.0, on) * f * (1.0 + pulse * 0.5 + r * 1.1 + near + flash * 0.9);
	COLOR = vec4(c * b * gain * power, 1.0) * COLOR.a * step(0.01, m.a);
}
