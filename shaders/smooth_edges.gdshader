shader_type canvas_item;
render_mode unshaded;

// Smooth, anti-aliased edges for the whole café (FXAA, "lite" version).
//
// Godot's Compatibility renderer has no 2D MSAA, so shapes drawn in code have
// hard, stair-stepped pixel edges, unlike the soft painted characters. This
// pass finds those stair steps and blends along them, so the counter, the
// coffee machine, the pastries, the tables, Hazel and the outlines from
// anime_look.gdshader all get soft edges like the painted art.
//
// Runs once over the café scene (the SmoothEdges node, drawn last in
// cafe_environment.tscn). The HUD is on its own layer and stays sharp.
// Cost: 9 texture reads per pixel.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float span_max = 8.0;           // Longest blend along an edge, in pixels.
uniform float reduce_mul = 0.125;       // Lower = smooths more gentle gradients too.
uniform float reduce_min = 0.0078125;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 nw = textureLod(screen_tex, uv + vec2(-1.0, -1.0) * px, 0.0).rgb;
	vec3 ne = textureLod(screen_tex, uv + vec2(1.0, -1.0) * px, 0.0).rgb;
	vec3 sw = textureLod(screen_tex, uv + vec2(-1.0, 1.0) * px, 0.0).rgb;
	vec3 se = textureLod(screen_tex, uv + vec2(1.0, 1.0) * px, 0.0).rgb;
	vec3 m = textureLod(screen_tex, uv, 0.0).rgb;
	float l_nw = luma(nw);
	float l_ne = luma(ne);
	float l_sw = luma(sw);
	float l_se = luma(se);
	float l_m = luma(m);
	float l_min = min(l_m, min(min(l_nw, l_ne), min(l_sw, l_se)));
	float l_max = max(l_m, max(max(l_nw, l_ne), max(l_sw, l_se)));

	// Direction along the edge.
	vec2 dir = vec2(-((l_nw + l_ne) - (l_sw + l_se)), (l_nw + l_sw) - (l_ne + l_se));
	float reduce = max((l_nw + l_ne + l_sw + l_se) * 0.25 * reduce_mul, reduce_min);
	float rcp_min = 1.0 / (min(abs(dir.x), abs(dir.y)) + reduce);
	dir = clamp(dir * rcp_min, vec2(-span_max), vec2(span_max)) * px;

	vec3 a = 0.5 * (textureLod(screen_tex, uv + dir * (1.0 / 3.0 - 0.5), 0.0).rgb
		+ textureLod(screen_tex, uv + dir * (2.0 / 3.0 - 0.5), 0.0).rgb);
	vec3 b = a * 0.5 + 0.25 * (textureLod(screen_tex, uv + dir * -0.5, 0.0).rgb
		+ textureLod(screen_tex, uv + dir * 0.5, 0.0).rgb);
	float l_b = luma(b);
	COLOR = vec4((l_b < l_min || l_b > l_max) ? a : b, 1.0);
}
