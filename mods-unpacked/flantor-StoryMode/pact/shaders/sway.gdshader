shader_type canvas_item;
render_mode unshaded;

// A layer that hangs or grows (#478): its rows lean in whole pixels.
uniform float clock = 0.0;
uniform float amp = 1.6;
uniform float foot = 1.0;          // UV.y that stays put (0 hangs, 1 stands)

void fragment() {
	vec2 sz = 1.0 / TEXTURE_PIXEL_SIZE;
	float far_ = abs(UV.y - foot);
	float o = round((sin(clock * 0.9 + UV.x * 21.0) + 0.5 * sin(clock * 1.7 + UV.x * 53.0)) * amp * far_);
	COLOR = texture(TEXTURE, UV + vec2(o / sz.x, 0.0)) * COLOR;
}
