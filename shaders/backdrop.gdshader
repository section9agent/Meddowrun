// A painted backdrop, like the flats behind a 1970s TV set: a soft sky
// gradient, a few painted stars, a big painted sun or moon and a hill line.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 top_color : source_color = vec3(0.16, 0.1, 0.36);
uniform vec3 bottom_color : source_color = vec3(0.95, 0.55, 0.5);
uniform vec3 orb_color : source_color = vec3(1.0, 0.5, 0.2);
uniform vec2 orb_pos = vec2(0.5, 0.62);
uniform float orb_radius = 0.16;
uniform vec3 hill_color : source_color = vec3(0.86, 0.45, 0.6);
uniform float hill_height = 0.22;
uniform float star_amount = 0.6;
uniform float energy = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	vec3 c = mix(bottom_color, top_color, smoothstep(0.0, 1.0, uv.y));
	// Painted stars: chunky dots, slightly uneven, the way a brush leaves them.
	vec2 cell = floor(uv * vec2(60.0, 40.0));
	float h = hash(cell);
	vec2 f = fract(uv * vec2(60.0, 40.0)) - 0.5;
	float star = step(0.93, h) * smoothstep(0.16, 0.05, length(f));
	c += vec3(1.0, 0.95, 0.9) * star * star_amount * smoothstep(0.35, 0.8, uv.y);
	// The orb, with a painted halo.
	float d = distance(uv * vec2(1.6, 1.0), orb_pos * vec2(1.6, 1.0));
	c = mix(c, orb_color * 1.4, smoothstep(orb_radius, orb_radius - 0.01, d));
	c += orb_color * 0.35 * smoothstep(orb_radius * 2.6, orb_radius, d);
	// A soft rolling hill line along the bottom.
	float hill = hill_height + 0.05 * sin(uv.x * 7.0) + 0.03 * sin(uv.x * 17.0 + 1.3);
	c = mix(c, hill_color, smoothstep(hill + 0.004, hill - 0.004, uv.y));
	ALBEDO = c * energy;
}
