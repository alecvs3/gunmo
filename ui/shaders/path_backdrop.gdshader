shader_type canvas_item;

uniform vec2 cam_offset = vec2(0.0, 0.0);
uniform float cam_zoom = 1.0;
uniform vec2 view_size = vec2(1024.0, 600.0);
uniform float time_sec = 0.0;
uniform float ring_step = 110.0;
uniform int spoke_count = 8;
uniform vec4 family_color_0 : source_color = vec4(0.92, 0.38, 0.34, 1.0);
uniform vec4 family_color_1 : source_color = vec4(0.30, 0.82, 0.88, 1.0);
uniform vec4 family_color_2 : source_color = vec4(0.32, 0.82, 0.54, 1.0);
uniform vec4 family_color_3 : source_color = vec4(0.64, 0.50, 0.96, 1.0);

const mat2 FBM_ROT = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));

vec2 mod289_v2(vec2 x) {
	return x - floor(x * (1.0 / 289.0)) * 289.0;
}

vec3 mod289_v3(vec3 x) {
	return x - floor(x * (1.0 / 289.0)) * 289.0;
}

vec3 permute(vec3 x) {
	return mod289_v3(((x * 34.0) + 1.0) * x);
}

// Ashima 2D simplex noise in [-1.0, 1.0] — triangular lattice, zero square grid seams.
float snoise(vec2 v) {
	const vec4 C = vec4(
		0.211324865405187,
		0.366025403784439,
		-0.577350269189626,
		0.024390243902439
	);
	vec2 i = floor(v + dot(v, C.yy));
	vec2 x0 = v - i + dot(i, C.xx);
	vec2 i1 = (x0.x > x0.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	vec4 x12 = x0.xyxy + C.xxzz;
	x12.xy -= i1;

	i = mod289_v2(i);
	vec3 p = permute(permute(i.y + vec3(0.0, i1.y, 1.0)) + i.x + vec3(0.0, i1.x, 1.0));

	vec3 m = max(0.5 - vec3(dot(x0, x0), dot(x12.xy, x12.xy), dot(x12.zw, x12.zw)), 0.0);
	m = m * m;
	m = m * m;

	vec3 x = 2.0 * fract(p * C.www) - 1.0;
	vec3 h = abs(x) - 0.5;
	vec3 ox = floor(x + 0.5);
	vec3 a0 = x - ox;
	m *= 1.79284291400159 - 0.85373472095314 * (a0 * a0 + h * h);

	vec3 g;
	g.x = a0.x * x0.x + h.x * x0.y;
	g.yz = a0.yz * x12.xz + h.yz * x12.yw;
	return 130.0 * dot(m, g);
}

// 4-octave rotated simplex fBm normalized to [0.0, 1.0].
float fbm4(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * snoise(p);
		p = FBM_ROT * p * 2.02 + vec2(13.7, -9.2);
		amp *= 0.5;
	}
	return 0.5 + 0.5 * (sum / 0.9375);
}

// High-entropy hash for crisp micro-stars (no sine banding).
vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

vec3 star_layer(
	vec2 screen_p,
	vec2 v_size,
	vec2 c_offset,
	float cell_px,
	float parallax,
	float threshold,
	float t
) {
	vec2 uv = (screen_p - v_size * 0.5 + c_offset * parallax) / cell_px;
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	vec2 h = hash22(cell);
	if (h.x < threshold) {
		return vec3(0.0);
	}
	vec2 jitter = (hash22(cell + vec2(17.3, 41.9)) - 0.5) * 0.68;
	float d = length(f - jitter);
	float twinkle = 0.62 + 0.38 * sin(t * (1.2 + h.y * 2.2) + h.x * 50.0);
	float core = smoothstep(0.085, 0.012, d);
	vec3 star_col = mix(vec3(0.78, 0.87, 1.0), vec3(1.0, 0.93, 0.78), h.y);
	return star_col * core * twinkle;
}

void fragment() {
	vec2 screen_p = UV * view_size;
	float zoom = max(cam_zoom, 0.1);
	vec2 world_p = (screen_p - view_size * 0.5) / zoom + cam_offset;
	float dist = length(world_p);

	// 1. Tactical Observatory base gradient matching HudMenu.WINDOW_FILL (0.08, 0.09, 0.11).
	vec3 slate_outer = vec3(0.076, 0.086, 0.108);
	vec3 navy_mid = vec3(0.068, 0.084, 0.122);
	vec3 navy_center = vec3(0.092, 0.118, 0.172);
	vec3 col = mix(navy_center, navy_mid, smoothstep(0.0, 360.0, dist));
	col = mix(col, slate_outer, smoothstep(320.0, 820.0, dist));
	col += vec3(0.24, 0.19, 0.09) * exp(-dist * 0.0062) * 0.32;

	// 2. Domain-warped 4-octave simplex nebula (dusty sapphire + subtle amber filaments).
	vec2 cloud_p = world_p * 0.00175;
	vec2 drift_a = vec2(time_sec * 0.007, -time_sec * 0.0045);
	vec2 drift_b = vec2(-time_sec * 0.005, time_sec * 0.008);
	vec2 warp = vec2(
		snoise(cloud_p * 0.85 + drift_a),
		snoise(cloud_p * 0.85 + vec2(5.2, 1.3) + drift_b)
	);
	float neb_raw = fbm4(cloud_p + warp * 0.40 + drift_a * 0.45);
	float neb_cloud = smoothstep(0.32, 0.82, neb_raw);
	float neb_filament = pow(max(1.0 - abs(snoise(cloud_p * 1.40 - warp * 0.32 + drift_b)), 0.0), 3.0);

	float radial_mask = smoothstep(55.0, 240.0, dist) * (1.0 - smoothstep(540.0, 880.0, dist));
	col += vec3(0.095, 0.155, 0.275) * neb_cloud * 0.24 * (0.45 + 0.55 * radial_mask);
	col += vec3(0.28, 0.21, 0.10) * neb_filament * radial_mask * 0.11;

	// 3. C-infinity cardinal family washes (North=Ordnance, East=Precision, South=Vanguard, West=Tactician).
	vec2 dir = world_p / max(dist, 0.001);
	float w0 = pow(max(dot(dir, vec2(0.0, -1.0)), 0.0), 2.2);
	float w1 = pow(max(dot(dir, vec2(1.0,  0.0)), 0.0), 2.2);
	float w2 = pow(max(dot(dir, vec2(0.0,  1.0)), 0.0), 2.2);
	float w3 = pow(max(dot(dir, vec2(-1.0, 0.0)), 0.0), 2.2);
	vec3 fam_tint = (
		family_color_0.rgb * w0
		+ family_color_1.rgb * w1
		+ family_color_2.rgb * w2
		+ family_color_3.rgb * w3
	) / max(w0 + w1 + w2 + w3, 0.001);
	col += fam_tint * (0.35 + 0.65 * neb_cloud) * radial_mask * 0.085;

	// 4. Refined astrolabe rings & radial spokes (analytic pixel distance — zero fwidth / atan seam).
	float step_r = max(ring_step, 10.0);
	float ring_px = abs(fract(dist / step_r + 0.5) - 0.5) * step_r * zoom;
	float ring_line = 1.0 - smoothstep(0.42, 1.38, ring_px);
	float ring_fade = smoothstep(28.0, 95.0, dist) * (1.0 - smoothstep(615.0, 820.0, dist));
	vec3 chart_silver = vec3(0.68, 0.76, 0.88);
	vec3 chart_gold = vec3(0.92, 0.78, 0.42);
	col += chart_silver * ring_line * ring_fade * 0.052;

	float outer_rim_px = abs(dist - 605.0) * zoom;
	float outer_rim = 1.0 - smoothstep(0.50, 1.55, outer_rim_px);
	col += chart_gold * outer_rim * 0.085;

	float angle = atan(world_p.y, world_p.x);
	float spoke_k = max(float(spoke_count) * 0.5, 1.0);
	float spoke_px = (abs(sin(angle * spoke_k)) / spoke_k) * dist * zoom;
	float spoke_line = 1.0 - smoothstep(0.42, 1.38, spoke_px);
	float spoke_fade = smoothstep(42.0, 115.0, dist) * (1.0 - smoothstep(590.0, 790.0, dist));
	col += chart_silver * spoke_line * spoke_fade * 0.034;

	// 5. Dual-layer parallax micro-starfield.
	vec3 stars = vec3(0.0);
	stars += star_layer(screen_p, view_size, cam_offset, 30.0, 0.07, 0.87, time_sec) * 0.28;
	stars += star_layer(screen_p, view_size, cam_offset, 62.0, 0.15, 0.86, time_sec) * 0.44;
	col += stars;

	// 6. Pixel-space rounded-rect alpha feather into HudMenu._window (no harsh black box cut).
	vec2 half_view = view_size * 0.5;
	vec2 q_box = abs(screen_p - half_view) - max(half_view - vec2(18.0), vec2(1.0));
	float edge_sdf = -(length(max(q_box, vec2(0.0))) + min(max(q_box.x, q_box.y), 0.0));
	float edge_alpha = smoothstep(-14.0, 40.0, edge_sdf);
	col = mix(slate_outer, col, smoothstep(-8.0, 52.0, edge_sdf));

	COLOR = vec4(col, edge_alpha * 0.94);
}
