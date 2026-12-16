shader_type spatial;

uniform vec3 skin_base : source_color = vec3(0.92, 0.72, 0.58);
uniform vec3 skin_scalp_tint : source_color = vec3(0.88, 0.67, 0.54);
uniform vec3 skin_deep_tint : source_color = vec3(0.83, 0.62, 0.50);
uniform vec3 cheek_blush : source_color = vec3(0.92, 0.48, 0.45);
uniform vec3 rim_warmth : source_color = vec3(0.96, 0.81, 0.68);
uniform float bald_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float shine_boost : hint_range(0.0, 2.0) = 0.0;

varying vec3 v_local_norm;

void vertex() {
	v_local_norm = normalize(NORMAL);
}

void fragment() {
	vec3 n = normalize(v_local_norm);

	// Smooth stylized hairline + concentric zone skin warmth
	float scalp_mask = smoothstep(-0.14, 0.12, n.y - n.z * 0.48);
	float arc_dist = acos(clamp(n.y, -1.0, 1.0)) * 48.0;
	float deep_zone = smoothstep(18.0, 74.0, arc_dist);

	vec3 scalp_col = mix(skin_scalp_tint, skin_deep_tint, deep_zone * 0.55);
	vec3 col = mix(skin_base, scalp_col, scalp_mask * 0.65);

	// Subtle cozy zone rings matching the 5 scalp biomes (17m, 34m, 55m, 78m)
	float ring1 = 1.0 - smoothstep(0.0, 0.65, abs(arc_dist - 17.0));
	float ring2 = 1.0 - smoothstep(0.0, 0.75, abs(arc_dist - 34.0));
	float ring3 = 1.0 - smoothstep(0.0, 0.85, abs(arc_dist - 55.0));
	float ring4 = 1.0 - smoothstep(0.0, 0.90, abs(arc_dist - 78.0));
	float zone_line = clamp(ring1 + ring2 + ring3 + ring4, 0.0, 1.0) * scalp_mask;
	col = mix(col, vec3(0.96, 0.84, 0.70), zone_line * 0.24);

	// Soft peach-pink blushing sleeping cheeks (+Z front hemisphere)
	vec3 left_cheek = normalize(vec3(-0.41, -0.25, 0.88));
	vec3 right_cheek = normalize(vec3(0.41, -0.25, 0.88));
	float cheek_l = smoothstep(0.952, 0.992, dot(n, left_cheek));
	float cheek_r = smoothstep(0.952, 0.992, dot(n, right_cheek));
	col = mix(col, cheek_blush, clamp(cheek_l + cheek_r, 0.0, 1.0) * 0.52);

	// Fine organic skin grain + delicate scalp follicles that polish away into a smooth egg
	float gloss_factor = clamp(bald_ratio * 0.90 + shine_boost * 0.30, 0.0, 1.0);
	vec3 p = n * 86.0;
	vec3 p2 = n * 172.0;
	float grain = sin(p.x) * sin(p.y) * sin(p.z);
	float micro = sin(p2.x + 1.3) * sin(p2.y - 0.7) * sin(p2.z + 2.1);
	float pore = smoothstep(0.82, 0.96, grain) * scalp_mask * (1.0 - gloss_factor * 0.85);
	col -= vec3(0.038, 0.034, 0.030) * pore;
	col += vec3(0.014, 0.010, 0.008) * micro * (1.0 - gloss_factor * 0.65);

	// Warm porcelain egg-shell glow & gentle subsurface skin warmth as the head turns bald
	col = mix(col, vec3(0.97, 0.83, 0.70), scalp_mask * gloss_factor * 0.26);

	// Soft velvety Fresnel rim (Nintendo / Pixar daylight warmth + subtle peach SSS limb glow)
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.8);
	col = mix(col, rim_warmth, fresnel * 0.18);
	// Soft warm wrap bounce near crown so the curved planet feels tactile & sculptural
	float crown_soft = smoothstep(0.2, 0.95, n.y);
	col += vec3(0.025, 0.018, 0.012) * crown_soft;

	ALBEDO = col;
	ROUGHNESS = mix(0.64, 0.10, scalp_mask * gloss_factor);
	SPECULAR = mix(0.38, 0.96, scalp_mask * gloss_factor);
	CLEARCOAT = scalp_mask * (0.08 + gloss_factor * 0.92);
	CLEARCOAT_ROUGHNESS = mix(0.42, 0.04, gloss_factor);
	SSS_STRENGTH = 0.22;

	// Cheerful sunny halo gleam on the bald crown!
	float crown_gleam = pow(clamp(n.y, 0.0, 1.0), 3.2) * gloss_factor;
	EMISSION = vec3(1.0, 0.94, 0.80) * crown_gleam * (0.055 + shine_boost * 0.065);
}
