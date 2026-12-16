// Painted night backdrop: indigo to pink horizon, stars, soft nebula, a big pale moon disc.
shader_type sky;

float hash13(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 horizon = vec3(0.95, 0.5, 0.55);
	vec3 mid = vec3(0.32, 0.14, 0.48);
	vec3 top = vec3(0.04, 0.03, 0.16);
	vec3 col = mix(horizon, mid, smoothstep(-0.02, 0.22, h));
	col = mix(col, top, smoothstep(0.22, 0.85, h));

	// Nebula wisps.
	float neb = sin(d.x * 7.0 + sin(d.z * 5.0)) * sin(d.z * 6.0 + d.y * 9.0) * sin(d.y * 11.0 + d.x * 3.0);
	neb = smoothstep(0.15, 0.9, neb) * smoothstep(0.1, 0.5, h);
	col += neb * vec3(0.35, 0.12, 0.45) * 0.6;

	// Stars.
	vec3 cell = floor(d * 360.0);
	float s = hash13(cell);
	float tw = 0.6 + 0.4 * s;
	col += step(0.9965, s) * tw * smoothstep(0.03, 0.2, h) * vec3(1.0, 0.95, 1.0) * 1.6;

	// Moon disc.
	vec3 mdir = normalize(vec3(-0.35, 0.32, -1.0));
	float m = dot(d, mdir);
	col = mix(col, vec3(1.0, 0.72, 0.78) * 1.6, smoothstep(0.9975, 0.9982, m));
	col += vec3(0.9, 0.4, 0.6) * pow(max(m, 0.0), 400.0) * 0.6;

	// Below the horizon: soft lavender haze.
	col = mix(col, vec3(0.45, 0.3, 0.55), smoothstep(0.0, -0.15, h));
	COLOR = col;
}
