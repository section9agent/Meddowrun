// A painted mountain range along a wall, in the blues of the Fold's tube room:
// two rows of jagged peaks, darker in front, over a pale wall.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 wall_color : source_color = vec3(0.86, 0.85, 0.88);
uniform vec3 far_color : source_color = vec3(0.42, 0.48, 0.86);
uniform vec3 near_color : source_color = vec3(0.16, 0.2, 0.5);
uniform float seed = 0.0;

float ridge(float x, float s) {
	float h = 0.0;
	h += abs(fract(x * 0.9 + s) - 0.5) * 0.9;
	h += abs(fract(x * 2.3 + s * 1.7) - 0.5) * 0.35;
	h += abs(fract(x * 5.1 + s * 3.1) - 0.5) * 0.12;
	return h;
}

void fragment() {
	float x = UV.x * 6.0 + seed;
	float y = 1.0 - UV.y;
	vec3 col = wall_color;
	float far_top = 0.42 + ridge(x * 0.7, 0.3) * 0.55;
	float near_top = 0.25 + ridge(x, 0.7) * 0.5;
	if (y < far_top) col = mix(far_color, wall_color, 0.15 + 0.25 * y);
	if (y < near_top) col = near_color * (0.85 + 0.3 * y);
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
