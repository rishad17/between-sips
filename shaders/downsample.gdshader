shader_type canvas_item;

// Smooth shrink for pictures drawn 4x bigger (the shop pictures in
// decorate_mode.gd). Each screen pixel becomes the average of the 4x4 block
// it covers, which gives soft, anti-aliased edges.
//
// Four reads are enough: each one sits on a corner between four texels, and
// linear filtering averages those four for free. The texture must use linear
// filtering and be drawn at exactly a quarter of its size.

varying vec4 tint;

void vertex() {
	tint = COLOR;  // The node's modulate (COLOR in fragment() already holds the texture).
}

void fragment() {
	vec2 t = TEXTURE_PIXEL_SIZE;
	vec4 sum = texture(TEXTURE, UV + vec2(-1.0, -1.0) * t)
		+ texture(TEXTURE, UV + vec2(1.0, -1.0) * t)
		+ texture(TEXTURE, UV + vec2(-1.0, 1.0) * t)
		+ texture(TEXTURE, UV + vec2(1.0, 1.0) * t);
	COLOR = sum * 0.25 * tint;
}
