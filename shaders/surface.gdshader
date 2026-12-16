// Floors and walls made in code, with no image files.
// Every pattern is worked out from the surface's place in the world, so it lines
// up across separate blocks and never stretches. A height value from the same
// pattern tilts the light a little (bump), so grout sinks, chips stand proud and
// plaster looks hand-trowelled.
//
// pattern: 0 plaster, 1 terrazzo, 2 tile, 3 carpet, 4 stone pavers,
//          5 checker tile, 6 ground and grass, 7 snow, 8 wood boards, 9 painted metal,
//          10 sheet linoleum, 11 herringbone parquet, 12 hexagon tile, 13 polished concrete,
//          14 cork
// style (carpet only): 0 heathered loop pile, 1 wide stripes, 2 zigzag, 3 shag
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform int pattern = 0;
uniform vec4 base_color : source_color = vec4(0.92, 0.82, 0.74, 1.0);
uniform vec4 accent_color : source_color = vec4(0.3, 0.25, 0.3, 1.0);
uniform vec4 grout_color : source_color = vec4(0.75, 0.72, 0.7, 1.0);
uniform float scale = 1.0;          // size of one tile, board or paver in metres
uniform float roughness_base = 0.6;
uniform float roughness_var = 0.2;
uniform float bump = 0.5;
uniform float metallic = 0.0;
uniform int style = 0;
uniform float grime = 0.4;         // soft darker patches, as if the place is lived in
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

varying vec3 wpos;
varying vec3 wnorm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	float n = hash21(p);
	return vec2(n, hash21(p + n + 17.0));
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

// Distance to the nearest scattered point, and that point's own random number.
vec2 voronoi(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float best = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash22(i + g);
			float d = length(g + o - f);
			if (d < best) {
				best = d;
				id = hash21(i + g + 3.1);
			}
		}
	}
	return vec2(best, id);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Pick the flat projection that faces this surface best.
	vec3 an = abs(wnorm);
	vec2 uv = an.y > max(an.x, an.z) ? wpos.xz : (an.x > an.z ? wpos.zy : wpos.xy);
	vec2 p = uv / scale;

	vec3 col = base_color.rgb;
	float h = 0.0;
	float rough = roughness_base;
	float metal_extra = 0.0;
	float large = fbm(uv * 0.35);

	if (pattern == 0) {
		// Plaster: soft trowel marks and faint unevenness.
		float n = fbm(uv * 3.0);
		float fine = vnoise(uv * 40.0);
		col *= 0.95 + 0.08 * n;
		h = n * 0.6 + fine * 0.15;
		rough += roughness_var * (fine - 0.5);
	} else if (pattern == 1) {
		// Terrazzo poured in big panels with thin brass strips between them. The stone
		// is fine, dense and broken, close in colour to the base, so it reads as one
		// speckled surface from standing height, not as dots.
		vec2 panel = uv / (scale * 2.4);
		vec2 pf = fract(panel);
		float strip = 1.0 - smoothstep(0.0, 0.006, min(min(pf.x, 1.0 - pf.x), min(pf.y, 1.0 - pf.y)));
		vec2 v1 = voronoi(uv * 38.0);
		vec2 v2 = voronoi(uv * 90.0 + 7.0);
		float n1 = vnoise(uv * 55.0);
		float chip1 = smoothstep(0.42, 0.30, v1.x + n1 * 0.18) * step(0.35, v1.y);
		float chip2 = smoothstep(0.38, 0.26, v2.x + n1 * 0.12) * step(0.5, v2.y);
		vec3 chip_col = mix(accent_color.rgb, grout_color.rgb, step(0.68, v1.y));
		chip_col = mix(chip_col, vec3(0.97, 0.95, 0.92), step(0.9, v1.y));
		col = mix(col, mix(col, chip_col, 0.4), chip1);
		col = mix(col, mix(col, accent_color.rgb, 0.25), chip2);
		// Each panel was poured on a different day.
		col *= 0.96 + 0.07 * hash21(floor(panel));
		col *= 0.95 + 0.08 * fbm(uv * 1.5);
		col = mix(col, vec3(0.78, 0.62, 0.36), strip * 0.9);
		h = (chip1 + chip2) * 0.12 - strip * 0.2;
		rough = roughness_base - 0.06 * chip1 - 0.2 * strip;
		metal_extra = strip * 0.8;
	} else if (pattern == 2 || pattern == 5) {
		// Tile: squares with sunk grout, each tile a hair different from its neighbours.
		vec2 cell = floor(p);
		vec2 f = fract(p);
		float gw = 0.035;
		float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float tile = smoothstep(gw * 0.5, gw, edge);
		float pick = hash21(cell);
		vec3 face = base_color.rgb;
		if (pattern == 5 && mod(cell.x + cell.y, 2.0) > 0.5) {
			face = accent_color.rgb;
		}
		face *= 0.95 + 0.08 * pick;
		face *= 0.97 + 0.05 * vnoise(uv * 18.0);
		col = mix(grout_color.rgb * (0.9 + 0.1 * vnoise(uv * 30.0)), face, tile);
		// Edges of glazed tiles round over a little.
		h = tile * (0.6 + 0.4 * smoothstep(gw, gw * 4.0, edge));
		rough = mix(0.9, roughness_base + roughness_var * (pick - 0.5) * 0.5, tile);
	} else if (pattern == 3) {
		// Carpet: dense fibre, worn a little along the paths people take, in one of
		// four 1970s weaves. No rings or spots.
		float fibre = vnoise(uv * 140.0) * 0.6 + vnoise(uv * 60.0 + 3.0) * 0.4;
		float heather = vnoise(uv * 9.0) * 0.5 + vnoise(uv * 23.0) * 0.5;
		float band = 0.0;
		if (style == 1) {
			// Wide stripes with a thin one between.
			float q = fract(p.x * 0.5);
			band = step(0.5, q) * 0.8 + smoothstep(0.02, 0.0, abs(q - 0.25)) * 0.6;
		} else if (style == 2) {
			// A soft zigzag running the length of the room.
			float z = abs(fract(p.y * 0.5) - 0.5) * 2.0;
			float q = fract(p.x * 0.5 + z * 0.5);
			band = smoothstep(0.42, 0.38, abs(q - 0.5)) * 0.75;
		} else if (style == 3) {
			// Shag: long tufts, deep and uneven.
			fibre = vnoise(uv * 70.0) * 0.5 + vnoise(uv * 33.0 + 5.0) * 0.5;
			band = smoothstep(0.55, 0.8, vnoise(uv * 14.0)) * 0.35;
		} else {
			band = smoothstep(0.45, 0.75, heather) * 0.3;
		}
		col = mix(col, accent_color.rgb, clamp(band, 0.0, 1.0));
		col *= 0.84 + 0.26 * fibre;
		col *= 0.95 + 0.08 * heather;
		h = fibre * (style == 3 ? 1.0 : 0.7);
		rough = 1.0;
	} else if (pattern == 4) {
		// Stone pavers in a running bond, each with its own tone and grain.
		vec2 q = vec2(p.x * 0.5, p.y);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float edge = min(min(f.x, 1.0 - f.x) * 2.0, min(f.y, 1.0 - f.y));
		float stone = smoothstep(0.02, 0.06, edge);
		float pick = hash21(cell);
		vec3 face = mix(base_color.rgb, accent_color.rgb, pick * 0.35);
		face *= 0.9 + 0.2 * fbm(uv * 4.0 + pick * 10.0);
		col = mix(grout_color.rgb, face, stone);
		h = stone * (0.7 + 0.3 * fbm(uv * 8.0));
		rough = mix(0.95, roughness_base, stone);
	} else if (pattern == 6) {
		// Ground: patchy grass and earth, with blades suggested by streaky noise.
		float pat = smoothstep(0.35, 0.65, fbm(uv * 0.8));
		float blades = vnoise(vec2(uv.x * 90.0, uv.y * 30.0)) * vnoise(uv * 45.0);
		col = mix(accent_color.rgb, base_color.rgb, pat);
		col *= 0.8 + 0.4 * blades;
		h = blades * 0.8 + pat * 0.3;
		rough = 0.95;
	} else if (pattern == 7) {
		// Snow: soft drifts, footprint-sized dents and a faint sparkle.
		float drift = fbm(uv * 1.2);
		float dents = smoothstep(0.25, 0.1, voronoi(uv * 1.6).x) * 0.3;
		col *= 0.93 + 0.08 * drift - dents * 0.08;
		h = drift - dents;
		float sparkle = step(0.985, hash21(floor(uv * 120.0)));
		EMISSION = vec3(0.6, 0.7, 1.0) * sparkle * 0.4;
		rough = 0.8 - sparkle * 0.5;
	} else if (pattern == 8) {
		// Wood boards running one way, with grain, knots and seams.
		vec2 q = vec2(p.x * 0.25, p.y);
		float board = floor(q.y);
		q.x += hash21(vec2(board, 1.0)) * 3.0;
		float seam_y = smoothstep(0.0, 0.04, min(fract(q.y), 1.0 - fract(q.y)));
		float seam_x = smoothstep(0.0, 0.01, min(fract(q.x), 1.0 - fract(q.x)));
		float grain = sin((q.y * 40.0 + fbm(vec2(q.x * 3.0, q.y * 10.0)) * 6.0)) * 0.5 + 0.5;
		vec3 wood = mix(base_color.rgb, accent_color.rgb, grain * 0.35 + hash21(vec2(board, 7.0)) * 0.25);
		col = wood * mix(0.45, 1.0, seam_y * seam_x);
		h = seam_y * seam_x * (0.8 + grain * 0.2);
		rough = roughness_base + grain * 0.1;
	} else if (pattern == 10) {
		// Sheet linoleum: soft marbled streaks, laid in long sheets with faint seams.
		float marb = fbm(vec2(uv.x * 1.2 + fbm(uv * 0.8) * 2.5, uv.y * 3.0));
		float fleck = step(0.93, vnoise(uv * 70.0)) * 0.5;
		col = mix(base_color.rgb, accent_color.rgb, smoothstep(0.35, 0.75, marb) * 0.45);
		col = mix(col, grout_color.rgb, fleck * 0.4);
		float seam = 1.0 - smoothstep(0.0, 0.004, abs(fract(uv.x / (scale * 2.0)) - 0.5) - 0.497);
		col *= 1.0 - seam * 0.25;
		h = marb * 0.2 - seam * 0.3;
		rough = roughness_base * 0.8 + roughness_var * (marb - 0.5);
	} else if (pattern == 11) {
		// Herringbone parquet: short blocks at right angles, each its own shade.
		vec2 q = p * vec2(1.0, 1.0) * 2.0;
		vec2 r = vec2(q.x - q.y, q.x + q.y);
		float flip = mod(floor(r.y), 2.0);
		vec2 bq = flip > 0.5 ? vec2(r.x * 0.25, r.y) : vec2(r.y, r.x * 0.25);
		bq.x += floor(bq.y) * 0.5;
		vec2 cell = floor(bq);
		vec2 f = fract(bq);
		float edge = min(min(f.x, 1.0 - f.x) * 4.0, min(f.y, 1.0 - f.y));
		float block = smoothstep(0.0, 0.05, edge);
		float pick = hash21(cell + flip * 31.0);
		float grain = sin(bq.x * 60.0 + fbm(bq * 4.0) * 5.0) * 0.5 + 0.5;
		vec3 wood = mix(base_color.rgb, accent_color.rgb, pick * 0.5 + grain * 0.15);
		col = wood * mix(0.62, 1.0, block);
		h = block * (0.85 + grain * 0.15);
		rough = roughness_base + grain * 0.08;
	} else if (pattern == 12) {
		// Hexagon tile with sunk grout.
		vec2 hp = p * vec2(1.0, 1.1547);
		vec2 a1 = mod(hp, vec2(1.0, 1.732)) - vec2(0.5, 0.866);
		vec2 b1 = mod(hp + vec2(0.5, 0.866), vec2(1.0, 1.732)) - vec2(0.5, 0.866);
		vec2 g = dot(a1, a1) < dot(b1, b1) ? a1 : b1;
		vec2 hid = hp - g;
		vec2 ag = abs(g);
		float d = max(dot(ag, normalize(vec2(1.0, 1.732))), ag.x);
		float tile = smoothstep(0.5, 0.46, d);
		float pick = hash21(floor(hid * 2.0 + 0.5) + 0.37);
		vec3 face = mix(base_color.rgb, accent_color.rgb, step(0.82, pick) * 0.6);
		face *= 0.95 + 0.08 * pick;
		col = mix(grout_color.rgb, face, tile);
		h = tile * 0.8;
		rough = mix(0.9, roughness_base, tile);
	} else if (pattern == 13) {
		// Polished concrete: cloudy, with faint aggregate, hairline cracks and saw cuts.
		float cloud = fbm(uv * 0.9);
		float agg = smoothstep(0.3, 0.2, voronoi(uv * 26.0).x) * 0.25;
		float crack = smoothstep(0.006, 0.0, abs(fbm(uv * 1.7) - 0.5)) * 0.15;
		vec2 cf = fract(uv / (scale * 4.0));
		float cut = 1.0 - smoothstep(0.0, 0.003, min(min(cf.x, 1.0 - cf.x), min(cf.y, 1.0 - cf.y)));
		col = mix(base_color.rgb, accent_color.rgb, cloud * 0.35);
		col *= 1.0 + agg * 0.3 - crack * 0.4 - cut * 0.35;
		h = cloud * 0.3 - crack - cut * 0.5;
		rough = roughness_base * 0.6 + cloud * 0.2;
	} else if (pattern == 14) {
		// Cork tiles: warm, crumbly, laid in squares.
		vec2 cell = floor(p);
		vec2 f = fract(p);
		float edge = smoothstep(0.0, 0.02, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		float crumb = vnoise(uv * 90.0) * 0.6 + vnoise(uv * 35.0) * 0.4;
		vec3 cork = mix(base_color.rgb, accent_color.rgb, crumb * 0.6 + hash21(cell) * 0.2);
		col = cork * mix(0.7, 1.0, edge);
		h = crumb * 0.6 * edge;
		rough = 0.95;
	} else {
		// Painted metal: fine brushing and a few soft scuffs.
		float brush = vnoise(vec2(uv.x * 200.0, uv.y * 4.0));
		col *= 0.95 + 0.07 * brush;
		h = brush * 0.15;
		rough = roughness_base + roughness_var * (brush - 0.5);
	}

	// Lived in: soft darker patches, faint scuffs and a fine grain over everything.
	col *= 1.0 - grime * 0.22 * smoothstep(0.45, 0.8, large);
	float scuff = smoothstep(0.72, 0.9, vnoise(vec2(uv.x * 2.0, uv.y * 14.0)) * vnoise(uv * 3.0 + 4.0) * 2.0);
	col *= 1.0 - grime * 0.12 * scuff;
	float micro = vnoise(uv * 220.0);
	col *= 0.97 + 0.05 * micro;
	h += micro * 0.08;

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = max(metal_extra, metallic);
	if (pattern != 7) {
		EMISSION = emission_color.rgb;
	}

	// Bump from the height, using screen-space slopes so no tangents are needed.
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhdx = dFdx(h);
	float dhdy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhdx * r1 + dhdy * r2);
	NORMAL = normalize(abs(det) * NORMAL - bump * 0.006 * grad);
}
