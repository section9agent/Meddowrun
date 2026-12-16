// Long plumes of orange smoke that swirl and shiver forever inside the glass pillars.
// Drawn on a few nested open cylinders, so it works on every renderer (phones included),
// unlike the fog-volume smoke, which only shows with the Forward+ renderer.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 smoke_color : source_color = vec3(1.0, 0.45, 0.12);
uniform vec3 core_color : source_color = vec3(1.0, 0.82, 0.5);
uniform float seed = 0.0;
uniform float twist = 1.6;        // turns of swirl along the plume's height
uniform float spin = 0.35;        // how fast the whole plume turns
uniform float rise = 0.32;        // how fast the smoke climbs
uniform float shiver = 1.0;       // strength of the fast vibration
uniform float opacity = 0.55;
uniform float half_height = 2.1;

varying vec3 local_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash31(i), hash31(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash31(i + vec3(0.0, 1.0, 0.0)), hash31(i + vec3(1.0, 1.0, 0.0)), f.x), f.y);
	float b = mix(mix(hash31(i + vec3(0.0, 0.0, 1.0)), hash31(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash31(i + vec3(0.0, 1.0, 1.0)), hash31(i + vec3(1.0, 1.0, 1.0)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	// A fine, fast tremble of the whole plume, a little different up its height.
	float h = VERTEX.y;
	float tremble = sin(TIME * 19.0 + h * 7.0 + seed * 3.1) * 0.6 + sin(TIME * 31.0 - h * 11.0 + seed) * 0.4;
	VERTEX.xz += NORMAL.xz * tremble * 0.012 * shiver;
	local_pos = VERTEX;
}

void fragment() {
	float h = local_pos.y;
	float ang = atan(local_pos.z, local_pos.x);
	// Swirl: the angle winds with height and turns over time, so streaks spiral upward.
	float a = ang + h * twist + TIME * spin + seed * 1.7;
	// Sample noise on a circle so there is no seam, stretched tall for long plumes.
	vec3 p = vec3(cos(a) * 1.4, h * 0.55 - TIME * rise, sin(a) * 1.4) + seed * 7.0;
	// Domain warp makes the plumes curl into each other.
	vec3 w = vec3(vnoise(p * 1.3 + vec3(0.0, TIME * 0.21, 0.0)), 0.0, vnoise(p * 1.3 + 9.7 - vec3(0.0, TIME * 0.17, 0.0)));
	p.xz += (w.xz - 0.5) * 1.6;
	float n = vnoise(p) * 0.62 + vnoise(p * 2.6 + vec3(0.0, -TIME * rise * 1.7, 0.0)) * 0.38;
	// Fast flicker, as if the smoke is vibrating.
	n += (sin(TIME * 23.0 + h * 13.0 + seed * 5.0) * 0.5 + 0.5) * 0.06 * shiver;
	float plume = smoothstep(0.42, 0.78, n);
	// Soft ends top and bottom, softer at grazing angles so it reads as a volume.
	float ends = smoothstep(half_height, half_height - 0.6, abs(h));
	float facing = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.3);
	ALBEDO = mix(smoke_color, core_color, smoothstep(0.65, 0.95, n));
	ALPHA = clamp(plume * ends * facing * opacity, 0.0, 1.0);
}
