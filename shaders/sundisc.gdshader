// A big hanging disc that glows like a sunset: pale gold centre fading to pink and violet.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 inner : source_color = vec3(1.0, 0.92, 0.7);
uniform vec3 middle : source_color = vec3(1.0, 0.55, 0.62);
uniform vec3 outer : source_color = vec3(0.55, 0.35, 0.85);
uniform float energy = 2.2;

void fragment() {
	// Drawn on a square quad; everything outside the circle is cut away.
	float r = length(UV - 0.5) * 2.0;
	if (r > 1.0) {
		discard;
	}
	vec3 c = mix(inner, middle, smoothstep(0.0, 0.55, r));
	c = mix(c, outer, smoothstep(0.5, 1.0, r));
	ALBEDO = c * energy;
}
