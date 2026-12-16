// Glowing four-point star with a ring, for the pyramid and the choir's floor.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec3 glow : source_color = vec3(1.0, 0.45, 0.2);
uniform vec3 core : source_color = vec3(0.55, 0.65, 1.0);
uniform float intensity = 2.0;
uniform float pulse = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float star = max(0.0, 1.0 - (abs(p.x) * 6.0 + abs(p.y)) ) + max(0.0, 1.0 - (abs(p.y) * 6.0 + abs(p.x)));
	float ring = smoothstep(0.08, 0.0, abs(r - 0.45));
	float disc = smoothstep(0.32, 0.25, r);
	float spokes = 0.5 + 0.5 * sin(atan(p.y, p.x) * 12.0 + TIME * 0.4);
	vec3 c = glow * (star * 1.2 + ring) + core * disc * (0.6 + 0.4 * spokes);
	float a = clamp(star + ring + disc, 0.0, 1.0) * smoothstep(1.0, 0.85, r);
	ALBEDO = c * intensity * (1.0 + pulse * 0.8 + 0.15 * sin(TIME * 1.3));
	ALPHA = a;
}
