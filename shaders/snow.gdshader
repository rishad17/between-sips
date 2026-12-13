shader_type canvas_item;
// Gently falling snow seen through the window: three layers of flakes at
// different sizes and speeds, swaying a little as they fall.

uniform vec2 rect_size = vec2(1060.0, 670.0);
uniform float amount : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(269.5, 183.3))) * 43758.5453);
}

float flakes(vec2 px, float cell, float speed, float seed) {
	vec2 uv = px / cell;
	uv.y -= TIME * speed;
	uv.x += sin(TIME * 0.7 + uv.y * 0.9 + seed) * 0.25;
	vec2 id = floor(uv);
	vec2 f = fract(uv) - 0.5;
	if (hash(id + seed) > 0.15 + amount * 0.55) {
		return 0.0;
	}
	vec2 offset = (vec2(hash(id + seed + 2.0), hash(id + seed + 5.0)) - 0.5) * 0.7;
	float radius = mix(0.05, 0.13, hash(id + seed + 9.0));
	return smoothstep(radius, radius * 0.3, length(f - offset));
}

void fragment() {
	vec2 px = UV * rect_size;
	float snow = flakes(px, 16.0, 1.8, 1.0) * 0.45
		+ flakes(px, 28.0, 1.2, 2.0) * 0.7
		+ flakes(px, 50.0, 0.75, 3.0);
	COLOR = vec4(vec3(1.0), clamp(snow, 0.0, 1.0) * 0.9 * smoothstep(0.0, 0.2, amount));
}
