shader_type canvas_item;
render_mode unshaded;

// "Anime look" for the café: soft cel-shading (light gathered into a few
// gentle bands), thin warm-coloured outlines where shapes meet, and a
// warmer, brighter, more saturated grade.
//
// Used twice (see cafe_environment.tscn):
//  - AnimeLook: a full-screen pass over the background layers (walls,
//    shelves, window, lamps). The window panes get only gentle lines, no cel.
//  - CounterGroup: a CanvasGroup around Suzanne's counter (group_mode = true),
//    which also outlines the counter's silhouette.
// Characters (and Hazel, who is painted) are drawn after the background pass
// and outside the group, so their painted art is never outlined twice.
// smooth_edges.gdshader then softens every edge in the café.
//
// Cost: 5 texture reads per pixel, fine on integrated GPUs.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float line_width = 1.3;         // Outline thickness in screen pixels.
uniform float line_threshold = 0.05;    // How big a brightness step makes a line.
uniform float line_strength = 0.95;
uniform vec3 line_tint = vec3(0.45, 0.3, 0.25);  // Lines = the local colour pushed toward warm brown.
uniform float cel_amount = 0.45;         // 0 = smooth shading, 1 = hard bands.
uniform float cel_bands = 5.0;
uniform float saturation = 1.25;
uniform vec3 warmth = vec3(1.04, 1.0, 0.95);
uniform float lift = 0.06;             // Brightens the darkest areas a little.
// Area (x, y, w, h in this node's UV) with fewer lines and no cel: the window panes.
uniform vec4 calm_rect = vec4(0.0);
uniform float calm_line_scale = 3.0;    // Line threshold multiplier inside calm_rect.
// CanvasGroup mode: the buffer has transparency; keep it and outline the silhouette.
uniform bool group_mode = false;
// Low graphics (phones): skip the outline search, keeping the cel bands and the grade.
// 1 texture read per pixel instead of 5.
uniform bool lines_enabled = true;

// Four diagonal neighbours: with linear filtering at 1.6 px they also cover
// the straight directions, at half the cost of eight samples.
const vec2 OFFSETS[4] = vec2[4](vec2(0.7, 0.7), vec2(-0.7, 0.7), vec2(0.7, -0.7), vec2(-0.7, -0.7));

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec4 read(vec2 uv) {
	vec4 c = textureLod(screen_tex, uv, 0.0);
	if (group_mode && c.a > 0.0001) {
		c.rgb /= c.a;  // The CanvasGroup buffer is premultiplied.
	}
	return c;
}

void fragment() {
	vec4 base = read(SCREEN_UV);
	vec3 col = base.rgb;
	float alpha = group_mode ? base.a : 1.0;
	bool calm = calm_rect.z > 0.0 && UV.x > calm_rect.x && UV.y > calm_rect.y
		&& UV.x < calm_rect.x + calm_rect.z && UV.y < calm_rect.y + calm_rect.w;

	float l = luma(col);
	// Soft cel-shading: brightness snaps gently toward a few bands.
	if (!calm && cel_amount > 0.0) {
		float x = l * cel_bands;
		float stepped = (floor(x) + smoothstep(0.3, 0.7, fract(x))) / cel_bands;
		col *= mix(1.0, clamp(stepped / max(l, 0.001), 0.6, 1.5), cel_amount);
	}

	// Outlines: a pixel next to something clearly brighter gets darker, so
	// bright shapes keep their size and gain a thin warm rim around them.
	vec2 px = SCREEN_PIXEL_SIZE * line_width;
	float brightest = 0.0;
	float most_alpha = 0.0;
	vec3 edge_col = col;
	if (lines_enabled) {
		for (int i = 0; i < 4; i++) {
			vec4 n = read(SCREEN_UV + OFFSETS[i] * px);
			float nl = group_mode ? luma(n.rgb) * step(0.5, n.a) : luma(n.rgb);
			brightest = max(brightest, nl);
			if (n.a > most_alpha) {
				most_alpha = n.a;
				edge_col = n.rgb;
			}
		}
	}
	float threshold = calm ? line_threshold * calm_line_scale : line_threshold;
	// A wide, soft ramp so lines fade in gently instead of snapping on (smoother edges).
	float line = smoothstep(threshold * 0.7, threshold * 3.0, brightest - l) * line_strength;
	if (group_mode && alpha < 0.5 && most_alpha > 0.5) {
		// Just outside the counter's silhouette: draw the outline there.
		col = edge_col;
		alpha = most_alpha;
		line = line_strength;
	}
	col = mix(col, col * line_tint, line);

	// Grade: lift the deepest shadows, richer colour, a touch warmer.
	col = col + lift * (1.0 - col);
	col = mix(vec3(luma(col)), col, saturation);
	col *= warmth;

	COLOR *= vec4(clamp(col, 0.0, 1.0), alpha);
}
