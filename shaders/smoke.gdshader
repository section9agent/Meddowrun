// Slow rising orange smoke inside the glass tubes (needs volumetric fog on).
shader_type fog;

uniform vec3 smoke_color : source_color = vec3(1.0, 0.42, 0.12);
uniform float density = 1.2;

float hash31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash31(i), hash31(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash31(i + vec3(0.0, 1.0, 0.0)), hash31(i + vec3(1.0, 1.0, 0.0)), f.x), f.y);
	float b = mix(mix(hash31(i + vec3(0.0, 0.0, 1.0)), hash31(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash31(i + vec3(0.0, 1.0, 1.0)), hash31(i + vec3(1.0, 1.0, 1.0)), f.x), f.y);
	return mix(a, b, f.z);
}

void fog() {
	vec3 p = WORLD_POSITION * vec3(2.2, 1.1, 2.2) + vec3(0.0, -TIME * 0.45, 0.0);
	p.x += sin(WORLD_POSITION.y * 1.7 + TIME * 0.6) * 0.6;
	float n = vnoise(p) * 0.65 + vnoise(p * 2.3) * 0.35;
	float edge = clamp(-SDF * 6.0, 0.0, 1.0);
	DENSITY = density * smoothstep(0.38, 0.72, n) * edge;
	ALBEDO = smoke_color;
	EMISSION = smoke_color * 0.9;
}
