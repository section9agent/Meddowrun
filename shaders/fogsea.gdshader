// A soft drifting fog layer for the sea of clouds below the overlook.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform vec3 tint : source_color = vec3(0.86, 0.76, 0.92);
uniform float opacity = 0.55;
uniform float drift = 0.02;

void fragment() {
	vec2 p = UV * 6.0 + vec2(TIME * drift, TIME * drift * 0.6);
	float n = sin(p.x * 1.3 + sin(p.y * 1.7)) * sin(p.y * 1.1 + sin(p.x * 0.9 + TIME * 0.05));
	n += 0.5 * sin(p.x * 3.1 - p.y * 2.3 + TIME * 0.08);
	float a = smoothstep(-0.6, 1.0, n) * opacity;
	vec2 e = abs(UV - 0.5) * 2.0;
	a *= 1.0 - smoothstep(0.7, 1.0, max(e.x, e.y));
	ALBEDO = tint;
	ALPHA = a;
}
