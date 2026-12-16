// A soft shaft of hazy light. Brightest where it starts, fading along its
// length and toward its edges. Works with or without volumetric fog.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.62, 0.32);
uniform float strength = 0.35;

void fragment() {
	float along = 1.0 - UV.y;
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(facing, 2.0);
	float drift = 0.85 + 0.15 * sin(TIME * 0.4 + UV.x * 12.0);
	ALBEDO = color * strength * edge * smoothstep(0.0, 0.6, along) * drift;
}
