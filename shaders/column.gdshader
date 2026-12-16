// The smoke inside the glass tubes, matched to stills from Emmanuel's Fold clip
// (IMG_49119): a dense, nearly solid column of fine-grained orange smoke, lit
// yellow-white from below, a little narrower at the base, filling most of the tube,
// with a lumpy top that churns slowly. Drawn on one capsule, so phones can afford it.
shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_opaque, shadows_disabled;

uniform vec3 base_color : source_color = vec3(1.0, 0.93, 0.62);   // lit from below
uniform vec3 mid_color : source_color = vec3(1.0, 0.6, 0.16);
uniform vec3 top_color : source_color = vec3(0.96, 0.44, 0.1);
uniform float seed = 0.0;
uniform float column_height = 2.9;   // capsule height in metres (its bottom sits at y = -h/2)
uniform float billow = 0.07;         // how far the lumps push out, in metres
uniform float churn = 0.11;          // how fast the lumps climb, in metres a second

varying vec3 lp;
varying float lump;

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
	float u = clamp((VERTEX.y + column_height * 0.5) / column_height, 0.0, 1.0);
	// Narrower and tighter at the base, widening to press against the glass above.
	float width = mix(0.72, 1.0, smoothstep(0.0, 0.45, u));
	vec3 q = VERTEX * 3.2 + vec3(seed * 5.0, -TIME * churn * 3.2, seed * 2.0);
	lump = vnoise(q) * 0.65 + vnoise(q * 2.1 + 3.7) * 0.35;
	// Billows: lumps push outward, most at the churning top.
	float push = (lump - 0.4) * billow * (0.6 + 0.9 * smoothstep(0.7, 1.0, u));
	VERTEX.xz *= width;
	VERTEX += NORMAL * push;
	lp = VERTEX;
}

void fragment() {
	float u = clamp((lp.y + column_height * 0.5) / column_height, 0.0, 1.0);
	// Fine grain, like packed smoke seen through glass.
	float grain = vnoise(lp * 26.0 + vec3(0.0, -TIME * churn * 26.0, seed)) * 0.5
		+ vnoise(lp * 58.0 + vec3(seed, -TIME * churn * 40.0, 0.0)) * 0.5;
	vec3 col = mix(base_color, mid_color, smoothstep(0.0, 0.3, u));
	col = mix(col, top_color, smoothstep(0.5, 1.0, u));
	// Lumps catch a little more light, hollows a little less.
	col *= 0.82 + 0.3 * lump + 0.16 * (grain - 0.5);
	// The edges thin out softly, so the column reads as smoke and not as plastic.
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	ALBEDO = col;
	ALPHA = clamp(0.55 + 0.45 * smoothstep(0.05, 0.45, facing) - 0.12 * (grain - 0.5), 0.0, 1.0) * smoothstep(0.0, 0.04, u);
}
