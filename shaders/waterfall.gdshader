// Falling water streaks for the overlook waterfall.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform vec3 tint : source_color = vec3(0.8, 0.9, 1.0);
uniform float speed = 0.7;

float hash11(float x) {
	return fract(sin(x * 91.17) * 43758.5453);
}

void fragment() {
	float col = floor(UV.x * 90.0);
	float r = hash11(col);
	float streak = fract(UV.y * (2.0 + r * 3.0) - TIME * speed * (0.8 + r));
	float a = smoothstep(0.0, 0.5, streak) * (0.35 + r * 0.5);
	a *= smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x);
	a *= smoothstep(0.0, 0.08, UV.y);
	ALBEDO = tint * (0.85 + 0.3 * r);
	ALPHA = clamp(a, 0.0, 0.9);
}
