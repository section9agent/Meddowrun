// A tall pointed window of light, like the glowing arch behind the speakers in the
// Fold's halls: a hazy orange-to-violet glow with a bright white rim and a dark cross.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_opaque;

uniform vec3 low_color : source_color = vec3(1.0, 0.5, 0.25);
uniform vec3 high_color : source_color = vec3(0.6, 0.45, 0.85);
uniform vec3 rim_color : source_color = vec3(1.0, 0.95, 1.0);
uniform float energy = 1.6;

float arch_d(vec2 p) {
	// p.x in -1..1, p.y in 0..1. A pointed arch: straight sides to 0.55, then two arcs.
	float side = abs(p.x);
	if (p.y < 0.55) return 1.0 - side;
	float d = 1.6 - length(vec2(side + 0.6, (p.y - 0.55) * 3.3));
	return d * 0.6;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float d = arch_d(p);
	if (d < 0.0) discard;
	vec3 col = mix(low_color, high_color, smoothstep(0.0, 1.0, p.y));
	float haze = 0.75 + 0.25 * sin(p.y * 9.0 + TIME * 0.3) * sin(p.x * 7.0 - TIME * 0.2);
	col *= haze;
	col = mix(col, rim_color, smoothstep(0.08, 0.0, d));
	ALBEDO = col * energy;
}
