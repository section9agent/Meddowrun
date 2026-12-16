// Full-screen 1970s film look: grade, halation, grain, softness, vignette, gate weave.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float grain_amount = 0.055;
uniform float halation = 0.45;
uniform float vignette_amount = 0.38;
uniform float aberration = 0.0022;
uniform float softness = 0.55;
uniform float weave = 0.0007;
uniform float fade_white = 0.0;
uniform float sit_focus = 0.0;
// Phones: skip the blurred screen reads (halation and softness). Cheaper and safer on mobile GPUs.
uniform bool lite = false;
// Each wing's grade (set by main.gd from WING_LOOK): the Fold's deep violet-blue
// darks, warm orange lights, rich colour.
uniform vec3 shadow_tint = vec3(0.96, 0.9, 1.1);
uniform vec3 high_tint = vec3(1.06, 0.99, 0.9);
uniform float saturation = 1.15;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	uv += vec2(sin(TIME * 1.7) * weave, cos(TIME * 1.31) * weave * 0.6);
	vec2 c = uv - 0.5;
	float d = dot(c, c);
	vec2 off = c * aberration * (1.0 + d * 4.0);

	vec3 col = vec3(0.0);
	if (lite) {
		col = textureLod(screen_tex, uv, 0.0).rgb;
	} else {
		col.r = textureLod(screen_tex, uv + off, softness).r;
		col.g = textureLod(screen_tex, uv, softness).g;
		col.b = textureLod(screen_tex, uv - off, softness).b;

		// Halation: a red-orange glow bleeding around bright areas.
		vec3 blur = textureLod(screen_tex, uv, 4.0).rgb * 0.6 + textureLod(screen_tex, uv, 5.5).rgb * 0.4;
		vec3 bright = max(blur - vec3(0.5), vec3(0.0));
		col += bright * vec3(1.0, 0.38, 0.2) * halation * 2.0;
	}

	// Grade: saturated, lifted magenta blacks, warm highlights, violet shadows.
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, saturation);
	col = col * 0.95 + vec3(0.03, 0.012, 0.045);
	col = mix(col, col * high_tint, smoothstep(0.45, 1.0, l));
	col = mix(col, col * shadow_tint, 1.0 - smoothstep(0.0, 0.4, l));

	// Grain, stronger in the dark.
	float n = hash12(floor(uv * vec2(1280.0, 800.0)) + fract(TIME * 7.13) * 91.0);
	col += (n - 0.5) * grain_amount * (1.3 - l);

	// Vignette (deepens when sitting).
	float v = vignette_amount + sit_focus * 0.25;
	col *= 1.0 - v * smoothstep(0.08, 0.6, d * 2.0);

	col = mix(col, vec3(1.0, 0.97, 0.93), fade_white);
	COLOR = vec4(col, 1.0);
}
