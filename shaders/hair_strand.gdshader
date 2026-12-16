shader_type spatial;
render_mode cull_disabled;

// INSTANCE_CUSTOM:
// r = encoded_type (0.0..0.4 = zone 0..4 normal hair; 1.0 = golden hair)
// g = phase_offset (0..6.28)
// b = damage_ratio (0.0 untouched -> 1.0 almost pulled out!)
// a = highlight_flag (0.0 normal, 1.0 hovered/targeted)

uniform float wind_strength : hint_range(0.0, 0.5) = 0.20;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.65;
uniform vec3 golden_base_color : source_color = vec3(0.98, 0.74, 0.12);
uniform vec3 golden_tip_color : source_color = vec3(1.0, 0.96, 0.66);

varying float v_height;
varying float v_type;
varying float v_damage;
varying float v_highlight;

void vertex() {
	// Derive root->tip height directly from Blender hair_strand.glb local Y (0.0 .. 3.45)
	// so it is 100% immune to glTF UV flip and exact for every vertex.
	v_height = clamp(VERTEX.y / 3.45, 0.0, 1.0);
	v_type = INSTANCE_CUSTOM.r;
	v_damage = clamp(INSTANCE_CUSTOM.b, 0.0, 1.0);
	v_highlight = INSTANCE_CUSTOM.a;

	float is_gold = step(0.85, v_type);
	float phase = INSTANCE_CUSTOM.g;
	float t = TIME * wind_speed + phase;

	// Flowing layered breeze anchored cleanly at scalp follicle
	float bend = v_height * v_height * wind_strength;
	float sway_x = sin(t) * bend + sin(t * 2.15 + phase * 0.7) * bend * 0.26;
	float sway_z = cos(t * 0.82 + phase * 1.3) * bend * 0.75;
	float extra = 1.0 + is_gold * 0.42;
	VERTEX.x += sway_x * extra;
	VERTEX.z += sway_z * extra;

	// Multi-tug incremental feedback: hair stretches upward & shudders when being tugged!
	if (v_damage > 0.01) {
		float shake = sin(TIME * 48.0 + phase * 5.0) * 0.06 * v_damage * (0.35 + v_height);
		VERTEX.x += shake;
		VERTEX.z += cos(TIME * 44.0 + phase * 3.0) * 0.06 * v_damage * (0.35 + v_height);
		VERTEX.y = VERTEX.y * (1.0 + v_damage * 0.24) + v_damage * 0.42;
	}

	if (v_highlight > 0.5) {
		VERTEX.xz *= 1.14;
	}
}

void fragment() {
	float is_gold = step(0.85, v_type);
	float zone_t = clamp(v_type * 2.5, 0.0, 1.0); // 0.0 (zone 0 soft) -> 1.0 (zone 4 iron)

	// Rich velvety raven-black hair biome palette (deep natural black, never washed-out gray!)
	vec3 base_soft = vec3(0.028, 0.025, 0.030);
	vec3 tip_soft  = vec3(0.068, 0.060, 0.070);
	vec3 base_deep = vec3(0.012, 0.015, 0.024);
	vec3 tip_deep  = vec3(0.036, 0.042, 0.064);

	vec3 hair_base = mix(base_soft, base_deep, zone_t);
	vec3 hair_tip  = mix(tip_soft, tip_deep, zone_t);
	vec3 normal_col = mix(hair_base, hair_tip, smoothstep(0.14, 0.96, v_height));

	// Pearly exposed hair root emerging from scalp as hair is tugged loose
	vec3 root_col = mix(vec3(0.16, 0.13, 0.13), vec3(0.95, 0.91, 0.85), v_damage);
	float root_mask = smoothstep(0.0, 0.09 + v_damage * 0.22, v_height);
	normal_col = mix(root_col, normal_col, root_mask);

	// Tight silky Pixar/anime "angel ring" sheen band along upper curve
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float silk_band = smoothstep(0.48, 0.65, v_height) * (1.0 - smoothstep(0.67, 0.84, v_height));
	vec3 silk_tint = mix(vec3(0.068, 0.070, 0.088), vec3(0.065, 0.085, 0.135), zone_t);
	normal_col += silk_tint * silk_band * (0.35 + 0.65 * (1.0 - ndv));

	// Subtle cool-sky rim to keep individual dark strands crisp and readable
	float rim = pow(1.0 - ndv, 3.0) * v_height;
	normal_col += vec3(0.035, 0.042, 0.058) * rim;

	vec3 gold_col = mix(golden_base_color, golden_tip_color, v_height);
	vec3 col = mix(normal_col, gold_col, is_gold);

	if (v_highlight > 0.5) {
		col = mix(col, vec3(0.98, 0.88, 0.52), 0.34);
	}

	ALBEDO = col;
	// Deep velvety canopy ambient occlusion at roots makes the black hair forest lush & grounded
	AO = mix(0.30, 1.0, smoothstep(0.0, 0.55, v_height));
	ROUGHNESS = mix(0.28, 0.18, is_gold);
	METALLIC = mix(0.06 + zone_t * 0.08, 0.48, is_gold);
	SPECULAR = mix(0.55, 0.92, is_gold);

	if (is_gold > 0.5) {
		float pulse = 0.38 + 0.22 * sin(TIME * 4.2 + v_height * 4.0);
		EMISSION = vec3(1.0, 0.84, 0.28) * pulse;
	} else if (v_damage > 0.01) {
		EMISSION = vec3(1.0, 0.91, 0.74) * v_damage * (1.0 - v_height) * 0.40;
	} else if (v_highlight > 0.5) {
		EMISSION = vec3(0.28, 0.24, 0.10);
	}
}
