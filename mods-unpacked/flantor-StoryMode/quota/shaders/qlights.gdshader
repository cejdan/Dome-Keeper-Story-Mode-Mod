shader_type canvas_item;
render_mode blend_add, unshaded;

// A Fill Quota layer's lights (#482), the pact's light maps (art/tools/pact/
// kit.py: R how bright, G when it wakes, B its hue, A lit at all) in the
// company's colours: hue 0 sodium amber, 0.5 warning red, 1 cold cyan-white.
// `dead` takes the lights out as the company dies (the $0 ending): each
// one fails at its own moment along G, with a last flicker.

uniform float wave = 2.0;          // how far the waking has come, 0..1.2 (2: all awake)
uniform float gain = 1.0;
uniform float asleep = 0.0;
uniform float pulse = 0.0;
uniform float ring = -1.0;
uniform float clock = 0.0;
uniform float flicker = 0.08;
uniform float near_x = -10000.0;
uniform float near_gain = 0.0;
uniform float dead = -1.0;         // 0..1.2 along G: off behind it, -1 none
uniform float blink = 0.0;         // red lights blink (the hauler's beacons)
uniform float hot = 0.0;           // the furnace: amber lights flare

const vec3 SODIUM = vec3(1.0, 0.62, 0.26);
const vec3 RED = vec3(1.0, 0.16, 0.12);
const vec3 COLD = vec3(0.62, 0.92, 1.0);

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	float b = m.r;
	float when = m.g;
	float h = m.b;
	float on = clamp((wave - when) / 0.05, 0.0, 1.0);
	float flash = exp(-max(0.0, wave - when) * 9.0) * step(when, wave) * step(wave, 1.6);
	float f = 1.0 + flicker * (sin(clock * (1.3 + h * 2.0) + when * 163.0) * 0.6 + sin(clock * 3.7 + when * 391.0) * 0.4);
	float r = ring >= 0.0 ? exp(-pow((when - ring) * 11.0, 2.0)) : 0.0;
	float near = near_gain * exp(-pow((UV.x / TEXTURE_PIXEL_SIZE.x - near_x) / 70.0, 2.0));
	vec3 c = h < 0.5 ? mix(SODIUM, RED, h * 2.0) : mix(RED, COLD, h * 2.0 - 1.0);
	float isred = 1.0 - abs(h - 0.5) * 2.0;
	float bl = mix(1.0, step(0.55, fract(clock * 0.8 + when * 7.0)), blink * step(0.7, isred));
	float hh = clamp((b - 0.75) * 4.0, 0.0, 1.0);
	c = mix(c, vec3(1.0, 0.97, 0.9), hh * 0.7);
	float flare = 1.0 + hot * (1.0 - smoothstep(0.0, 0.3, h)) * (0.6 + 0.4 * sin(clock * 7.0 + when * 50.0));
	float alive = 1.0;
	if (dead >= 0.0) {
		float k = dead - when;
		// a stutter just before it goes
		float stut = step(0.5, fract(sin(floor(clock * 14.0) + when * 911.0) * 43758.5));
		alive = k < 0.0 ? 1.0 : (k < 0.06 ? stut : 0.0);
	}
	float power = mix(asleep, 1.0, on) * f * bl * flare * alive * (1.0 + pulse * 0.5 + r * 1.1 + near + flash * 0.9);
	COLOR = vec4(c * b * gain * power, 1.0) * COLOR.a * step(0.01, m.a);
}
