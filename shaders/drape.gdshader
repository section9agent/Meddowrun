// Heavy stage curtains in bands of colour, like the curtained halls of the Fold:
// deep folds that catch the light on their ridges, hanging still with a slow sway.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 c0 : source_color = vec4(0.85, 0.32, 0.1, 1.0);
uniform vec4 c1 : source_color = vec4(0.75, 0.2, 0.55, 1.0);
uniform vec4 c2 : source_color = vec4(0.32, 0.22, 0.6, 1.0);
uniform vec4 c3 : source_color = vec4(0.95, 0.75, 0.2, 1.0);
uniform float bands = 4.0;        // how many colour bands across the width
uniform float folds = 30.0;       // folds across the width
uniform float depth = 0.12;       // how deep the folds are, in metres
uniform float width = 10.0;

varying float ridge;

void vertex() {
	float f = UV.x * folds * 6.2832;
	ridge = sin(f);
	VERTEX.z += ridge * depth + sin(TIME * 0.4 + UV.x * 5.0) * 0.02 * UV.y;
}

void fragment() {
	int b = int(floor(UV.x * bands)) % 4;
	vec3 col = b == 0 ? c0.rgb : (b == 1 ? c1.rgb : (b == 2 ? c2.rgb : c3.rgb));
	// Ridges catch light, hollows fall into near black.
	float shade = 0.35 + 0.65 * smoothstep(-1.0, 1.0, ridge);
	col *= shade;
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	// A little sheen on the ridges, like velvet.
	RIM = 0.4;
	RIM_TINT = 0.6;
}
