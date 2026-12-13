shader_type canvas_item;
// Procedural falling rain for the window view.
// Lightweight: a few hash lookups per pixel, drawn only over the window area.
// Put it on a ColorRect covering the window and set rect_size to its size.

uniform vec2 rect_size = vec2(1060.0, 670.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.65; // share of rain columns that are active
uniform float speed = 1.0;
uniform float wind = 0.12;                             // slant of the streaks
uniform vec4 rain_color : source_color = vec4(0.78, 0.84, 1.0, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.5;
uniform float mist : hint_range(0.0, 0.5) = 0.06;      // overall soft wash of rain haze

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

// One layer of streaks: column width, streak length (0-1 of a cell), cell height, fall speed.
float rain_layer(vec2 px, float column_width, float cell_height, float streak, float fall_speed, float seed) {
	px.x += px.y * wind;
	float column = floor(px.x / column_width);
	float h = hash(column * 12.9898 + seed);
	if (hash(column * 78.233 + seed * 3.7) > intensity) {
		return 0.0;
	}
	float fx = fract(px.x / column_width) - 0.5 - (h - 0.5) * 0.5;
	float thickness = 0.7 / column_width;
	float line = 1.0 - smoothstep(thickness * 0.4, thickness * 1.6, abs(fx));
	float fy = fract(px.y / cell_height - TIME * fall_speed * speed * (0.8 + 0.4 * h) + h * 17.0);
	float drop = smoothstep(0.0, streak, fy) * step(fy, streak);
	return line * drop;
}

void fragment() {
	vec2 px = UV * rect_size;
	float rain = 0.0;
	rain += rain_layer(px, 9.0, 120.0, 0.18, 2.6, 1.0) * 0.35;   // far, faint
	rain += rain_layer(px, 15.0, 180.0, 0.22, 3.2, 7.0) * 0.6;   // middle
	rain += rain_layer(px, 26.0, 260.0, 0.25, 4.0, 13.0) * 0.9;  // near, bright
	float alpha = clamp(rain * opacity + mist * intensity, 0.0, 1.0);
	COLOR = vec4(rain_color.rgb, alpha);
}
