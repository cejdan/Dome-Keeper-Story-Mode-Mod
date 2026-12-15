shader_type canvas_item;
render_mode unshaded, blend_add;

// A round soft light (or, `column`, one standing on the rect's foot) in dithered steps, one step per scene pixel (#478).
uniform vec4 col : source_color = vec4(1.0, 0.72, 0.34, 1.0);
uniform float power = 0.6;
uniform bool column = false;
uniform float steps = 9.0;
uniform vec2 px = vec2(240.0, 240.0);     // the rect's size in pixels

const float B[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 p = floor(UV * px);
	float d = length((p + 0.5) / px - 0.5) * 2.0;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.2) * power;
	if (column) {
		float x = abs((p.x + 0.5) / px.x - 0.5) * 2.0;
		float up = 1.0 - (p.y + 0.5) / px.y;
		x /= 0.72 + 0.28 * up;
		a = pow(clamp(1.0 - x * x, 0.0, 1.0), 1.4) * pow(1.0 - up, 0.8) * power;
	}
	float th = B[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))] / 16.0;
	a = floor(a * steps + th) / steps;
	COLOR = vec4(col.rgb, a * COLOR.a);
}
