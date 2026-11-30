shader_type canvas_item;
render_mode unshaded;

// The horror's tentacle skin (#371): every tentacle of the end game is one
// tube drawn by this shader (map/tentacle_skin.gd): the climbable ones in the
// ocean (#364) and the maze (#370), the giant coil round the ship (#368) and
// the arm that sets the ship down (#367).
//
// The mesh is a straight strip in "joint units": VERTEX.x = u (0 .. jn - 1,
// fractional), VERTEX.y = c (-1 .. 1 across). The vertex shader bends it along
// the joints in `jp` (positions, this node's space), each with its half width
// and arc length in `jw`. So a rig that moves only sends new joint positions;
// nothing is redrawn on the CPU.
//
// The fragment shader works in the world's pixels: every fragment takes the
// look of its world pixel's centre (s along the tube, y across it), so the
// tube is crisp pixel art at any zoom and angle, with a 1 px outline, the
// chamber tendrils' purple ramp (art/tools/make_chamber_art.py TEN) shaded as
// a cylinder lit from the top left, a 2 x 2 ordered dither between bands, a
// row of suckers on one side, and a slow swell that runs root to tip (it
// squishes the outline out by up to `swell_px`: drawn only, collision stays).
// Now and then an eye opens in it (Velle's little great eye, boss/pix.gd
// great_mini), looks about and shuts; `eye_gap` + `eye_awake` give a row of
// open eyes instead (the cutscene's arm, like the finale's tentacles).
// Under the lava's surface it scorches to maroon with a hot rim. All of it is
// on the shader's own clock: purely visual, the same on every peer and view.
// A tentacle in the background (the far ship's coil) pins it with `clock`:
// nothing behind the play area moves outside the cutscenes (#400).

uniform vec2 jp[128];             // joint positions, this node's space
uniform vec2 jw[128];             // per joint: (half width px, arc length px)
uniform int jn = 2;                // joints in use
uniform float grow = 3.0;          // mesh px past the half width (swell, outline)
uniform float back = -1.0;         // s under this is still in the wall: not drawn
uniform float lava_y = 1e9;        // world y of the lava's surface
uniform float soak_px = 30.0;      // px under the surface to fully scorched
uniform float fade_from = 1e9;     // px under the surface the tube starts to fade
uniform float fade_to = 2e9;
uniform float alpha = 1.0;
uniform float sucker_side = 1.0;   // +1: suckers on the tube's +y side
uniform float swell_px = 1.5;
uniform float swell_len = 150.0;   // px between swells
uniform float swell_speed = 1.0;
uniform float swell_tip = 0.0;     // px before the last joint over which the swell dies out (0: off)
uniform float seed = 0.0;
uniform float depth = 0.0;         // 0 up close .. 1 far back (hazier, darker)
uniform vec4 depth_tint : source_color = vec4(0.55, 0.16, 0.10, 1.0);
uniform float eyes = 1.0;          // 0: no eyes on this one
uniform float eye_gap = 0.0;       // px between eyes; 0: now and then (by its width)
uniform float eye_awake = 0.0;     // 1: every eye open (blinking), else open now and then
uniform float flash = 0.0;
uniform float clock = -1.0;        // >= 0: the look pinned at this time (a still background, #400); < 0: TIME
uniform float tone = 0.0;           // shifts the flesh's ramp (negative: darker)

varying vec2 world;
varying vec3 q;                    // s px, y px, half width px
varying vec2 nrm;                  // the tube's +y side, world

const vec3 TEN[5] = {vec3(0.106, 0.063, 0.188), vec3(0.184, 0.106, 0.322), vec3(0.318, 0.188, 0.522), vec3(0.455, 0.314, 0.690), vec3(0.647, 0.510, 0.878)};
const vec3 TEN_EDGE = vec3(0.039, 0.020, 0.078);
const vec3 SOAK[5] = {vec3(0.063, 0.008, 0.031), vec3(0.110, 0.020, 0.047), vec3(0.200, 0.039, 0.078), vec3(0.290, 0.067, 0.110), vec3(0.545, 0.176, 0.102)};
const vec3 SOAK_RIM = vec3(1.0, 0.86, 0.45);
const vec3 SUCKER = vec3(0.541, 0.310, 0.769);
const vec3 SUCKER_LIGHT = vec3(0.722, 0.580, 0.910);
const vec3 SCLERA = vec3(0.914, 0.886, 1.0);
const vec3 IRIS = vec3(1.0, 0.604, 0.122);
const vec3 IRIS_DEEP = vec3(0.761, 0.314, 0.047);
const vec3 PUPIL = vec3(0.078, 0.024, 0.039);
const vec3 LIGHT_DIR = vec3(-0.45, -0.78, 0.55);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	float u = VERTEX.x;
	float c = VERTEX.y;
	int n = max(jn, 2);
	int i = clamp(int(floor(u)), 0, n - 2);
	float f = clamp(u - float(i), 0.0, 1.0);
	vec2 a = jp[i];
	vec2 b = jp[i + 1];
	vec2 d = b - a;
	d = length(d) > 0.0001 ? normalize(d) : vec2(1.0, 0.0);
	vec2 dp = d;
	vec2 dn = d;
	if (i > 0 && length(a - jp[i - 1]) > 0.0001) {
		dp = normalize(a - jp[i - 1]);
	}
	if (i + 2 < n && length(jp[i + 2] - b) > 0.0001) {
		dn = normalize(jp[i + 2] - b);
	}
	// The cross line turns smoothly through each joint (the bisector there).
	vec2 t = f < 0.5 ? normalize(mix(normalize(dp + d), d, f * 2.0)) : normalize(mix(d, normalize(d + dn), f * 2.0 - 1.0));
	vec2 nn = vec2(-t.y, t.x);
	float hw = mix(jw[i].x, jw[i + 1].x, f);
	float s = mix(jw[i].y, jw[i + 1].y, f);
	float y = c * (hw + grow);
	vec2 p = mix(a, b, f) + nn * y;
	VERTEX = p;
	world = (MODEL_MATRIX * vec4(p, 0.0, 1.0)).xy;
	nrm = normalize((MODEL_MATRIX * vec4(nn, 0.0, 0.0)).xy);
	q = vec3(s, y, hw);
}

int ramp(float v, float dith) {
	return clamp(int(floor(clamp(v, 0.0, 1.0) * 4.0 + dith + 0.5)), 0, 4);
}

void fragment() {
	float now = clock >= 0.0 ? clock : TIME;
	// The world pixel this fragment is in, and the tube there at its centre.
	vec2 wc = floor(world) + 0.5;
	mat2 jw2 = mat2(dFdx(world), dFdy(world));
	vec2 dsc = abs(determinant(jw2)) > 1e-8 ? inverse(jw2) * (wc - world) : vec2(0.0);
	vec3 qc = q + dFdx(q) * dsc.x + dFdy(q) * dsc.y;
	float s = qc.x;
	float y = qc.y;
	float hw = max(qc.z, 0.0);
	if (s < back) {
		discard;
	}
	float tt = now * swell_speed;
	// The swell: a bulge that runs from the root to the tip.
	float ph = s / swell_len * 6.2832 - tt * 1.6 + seed * 3.1;
	float pulse = pow(max(0.0, sin(ph)), 6.0);
	// It dies out over the last swell_tip px (#430): a swell on the end reads
	// as a head. Off (0) for skins whose last joint isn't a tip.
	if (swell_tip > 0.0) {
		pulse *= clamp((jw[max(jn - 1, 0)].y - s) / swell_tip, 0.0, 1.0);
	}
	float h = hw + min(swell_px * pulse * clamp(hw / 8.0, 0.3, 1.0), grow - 1.5);
	// Suckers down one side, a row of little bumps on the outline.
	float sv = y * sucker_side;
	float spacing = clamp(hw * 0.7, 6.0, 16.0);
	float sk = floor(s / spacing + 0.5);
	float scs = sk * spacing;
	float sr = clamp(hw * 0.2, 1.5, 5.0) * (0.85 + 0.15 * sin(now * 2.0 + sk * 1.3 + seed));
	float sds = abs(s - scs);
	bool sucker_row = hw >= 4.0 && sv > 0.0;
	if (sucker_row && sds < sr) {
		h += min(1.0, grow - 1.5 - (h - hw)) * sqrt(max(0.0, 1.0 - (sds * sds) / (sr * sr)));
	}
	float ay = abs(y);
	if (ay > h || h < 0.6) {
		discard;
	}
	float v = clamp(y / max(h, 0.001), -1.0, 1.0);
	float e = h - ay;                         // px to the outline
	float tube = sqrt(max(0.0, 1.0 - v * v));
	// Lit from the top left: every tube, whichever way it runs, gets its full
	// range from the side facing the light to the side away.
	vec3 nrm3 = normalize(vec3(nrm * v, tube));
	vec3 ld = normalize(LIGHT_DIR);
	float lmax = max(0.2, length(vec2(dot(nrm, ld.xy), ld.z)));
	float lam = clamp(dot(nrm3, ld) / lmax * 0.85 + 0.15, 0.0, 1.0);
	int bx = int(floor(s)) & 1;
	int by = int(floor(y)) & 1;
	float bayer = (bx == 0 ? (by == 0 ? 0.0 : 0.75) : (by == 0 ? 0.5 : 0.25)) - 0.4;
	float dl = wc.y - lava_y;                // px under the lava's surface
	float soak = clamp(dl / soak_px, 0.0, 1.0);
	soak = floor(soak * 2.0 + 0.5) / 2.0;
	float edge_w = max(1.0, hw * 0.05);

	vec3 col;
	if (e < edge_w) {
		col = TEN_EDGE;
	} else {
		// Creases that wrap round the tube (closer near its sides).
		float csp = clamp(hw * 0.9, 7.0, 22.0);
		float cr = s + 0.5 * hw * (1.0 - tube);
		float crease = mod(cr, csp) < 1.0 && abs(v) < 0.8 ? 0.16 : 0.0;
		float val = -0.05 + tone + 0.15 * tube + 0.6 * lam + 0.24 * pulse - crease;
		col = TEN[ramp(val, bayer * 0.3)];
		// The shadow side's inner rim, a band of the darkest flesh.
		if (e < edge_w + 1.5 + hw * 0.06 && lam < 0.42) {
			col = TEN[0];
		}
		// A wet ridge on the lit side: a highlight with glints that come and go.
		if (lam > 0.93 && pulse < 0.5) {
			col = TEN[4];
		} else if (lam > 0.8) {
			vec2 cell = floor(vec2(s / 3.0, y / 2.0));
			float g = hash(cell + seed);
			if (g > 0.86 && sin(now * 2.3 + g * 40.0) > 0.4) {
				col = TEN[4];
			}
		}
		// The suckers: pale rings, dark mouths.
		if (sucker_row) {
			float vc = max(h - sr - 0.5, 0.0);
			vec2 dd = vec2(s - scs, (sv - vc) * 1.25);
			float dr = length(dd);
			if (dr < sr) {
				col = dr > sr - 1.2 ? (sv < vc ? SUCKER_LIGHT : SUCKER) : TEN_EDGE;
			}
		}
		// Now and then an eye (Velle's little great eye, boss/pix.gd
		// great_mini): mostly a shut seam in the flesh; every several seconds
		// it opens, looks about, blinks and shuts again. Drawn upright in the
		// world whichever way the tube runs; none under the lava.
		float esp = eye_gap > 0.0 ? eye_gap : max(hw * 9.0, 130.0);
		float ek = floor((s - esp * 0.4) / esp);
		float eh = hash(vec2(ek, seed * 1.7 + 0.3));
		if (eyes > 0.5 && hw >= 7.0 && (eh > 0.4 || eye_gap > 0.0) && dl < -2.0) {
			float ecs = (ek + 0.4) * esp + esp * 0.5;
			vec2 tw = vec2(nrm.y, -nrm.x);
			vec2 ew = tw * (s - ecs) + nrm * y;
			float erx = clamp(hw * 0.42, 3.5, 8.0);
			float ery = erx * 0.7;
			float period = 7.0 + 6.0 * fract(eh * 13.7);
			float ph2 = fract(now / period + eh * 3.0);
			float open = eye_awake >= 1.0 ? 1.0 : smoothstep(0.0, 0.04, ph2) * (1.0 - smoothstep(0.26, 0.31, ph2));
			float bl = fract(now * 0.45 + eh * 5.0);
			if (bl < 0.04) {
				open *= abs(bl / 0.02 - 1.0);
			}
			float r2 = (ew.x * ew.x) / ((erx + 1.0) * (erx + 1.0)) + (ew.y * ew.y) / ((ery + 1.0) * (ery + 1.0));
			float oy = ery * open;
			if (oy < 1.0) {
				// Shut: a dark seam with a lighter lid over it.
				if (abs(ew.x) < erx - 0.5) {
					float curve = 1.2 * (1.0 - (ew.x * ew.x) / (erx * erx));
					if (abs(ew.y - curve) < 0.6) {
						col = TEN_EDGE;
					} else if (abs(ew.y - curve + 1.0) < 0.6) {
						col = TEN[3];
					}
				}
			} else if (r2 < 1.0) {
				col = TEN_EDGE;
				float r3 = (ew.x * ew.x) / (erx * erx) + (ew.y * ew.y) / (oy * oy);
				if (r3 < 1.0) {
					col = SCLERA;
					vec2 look = vec2(sin(now * 0.6 + eh * 9.0), 0.4 * sin(now * 0.37 + eh * 4.0)) * vec2(erx * 0.35, ery * 0.25);
					vec2 id = ew - look;
					float ir = erx * 0.56;
					if (length(id) < ir) {
						col = length(id) > ir - 1.0 ? IRIS_DEEP : IRIS;
						if (abs(id.x) < (erx >= 6.0 ? 1.0 : 0.5)) {
							col = PUPIL;
						}
					}
				} else {
					col = TEN[3];
				}
			}
		}
	}
	// Under the lava: scorched maroon with a hot rim (no bright collar at the
	// surface since #427: it read as a lava bar drawn over the tentacle).
	if (soak > 0.0) {
		float lum = dot(col, vec3(0.3, 0.5, 0.2));
		vec3 sc = SOAK[ramp(lum * 1.9, bayer * 0.5)];
		if (e < edge_w + 1.0) {
			sc = SOAK_RIM;
		}
		col = mix(col, sc, soak);
	}
	if (depth > 0.0) {
		float lum2 = dot(col, vec3(0.3, 0.5, 0.2));
		col = mix(col, depth_tint.rgb * (0.4 + lum2), depth * 0.35);
	}
	col = mix(col, vec3(1.0), flash);
	float a = alpha * (1.0 - smoothstep(fade_from, fade_to, dl));
	COLOR = vec4(col, a) * COLOR;
}
