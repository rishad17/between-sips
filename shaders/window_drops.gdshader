shader_type canvas_item;
// Raindrops clinging to the café window glass. Two layers: small drops that
// stay put and a few bigger ones that slowly run down the glass.
// Cheap: no screen texture, just a few hashes per pixel.

uniform vec2 rect_size = vec2(1060.0, 670.0);
uniform float amount : hint_range(0.0, 1.0) = 0.6;   // how wet the glass is
uniform float opacity : hint_range(0.0, 1.0) = 0.8;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Returns (brightness, alpha) of the drop covering this pixel, if any.
vec2 drops(vec2 px, float cell, float fall_speed, float density, float seed) {
	vec2 uv = px / cell;
	float column = floor(uv.x);
	uv.y -= TIME * fall_speed * (0.4 + hash(vec2(column, seed)));
	vec2 id = floor(uv);
	vec2 f = fract(uv) - 0.5;
	if (hash(id + seed) > density) {
		return vec2(0.0);
	}
	vec2 offset = (vec2(hash(id + seed + 1.3), hash(id + seed + 7.1)) - 0.5) * 0.55;
	float radius = mix(0.09, 0.22, hash(id + seed + 3.7));
	vec2 d = (f - offset) * vec2(1.0, 0.82);
	float dist = length(d);
	float body = smoothstep(radius, radius * 0.7, dist);
	float rim = body - smoothstep(radius * 0.8, radius * 0.45, dist);
	float shine = smoothstep(radius * 0.45, 0.0, length(d - vec2(-0.35, -0.4) * radius));
	// A faint wet trail above drops that are running down.
	float trail = 0.0;
	if (fall_speed > 0.0) {
		trail = smoothstep(0.05, 0.0, abs(f.x - offset.x)) * smoothstep(offset.y, -0.5, f.y) * 0.35;
	}
	return vec2(0.55 + shine * 0.45, body * 0.18 + rim * 0.35 + shine * 0.55 + trail * 0.25);
}

void fragment() {
	vec2 px = UV * rect_size;
	vec2 a = drops(px, 22.0, 0.0, amount * 0.55, 1.0);
	vec2 b = drops(px + vec2(11.0, 0.0), 40.0, 0.0, amount * 0.35, 4.0);
	vec2 c = drops(px, 60.0, 0.12, amount * 0.22, 9.0);
	float alpha = clamp(a.y + b.y + c.y, 0.0, 1.0) * opacity * smoothstep(0.0, 0.15, amount);
	float light = max(max(a.x, b.x), c.x);
	COLOR = vec4(vec3(0.82, 0.88, 1.0) * (0.75 + 0.35 * light), alpha);
}
