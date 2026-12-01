shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

void fragment() {
	// glTF stores COLOR_0 in linear light. The Compatibility renderer lights
	// directly in sRGB, including vertex colours read by a custom material.
	vec3 dye = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		dye = mix(1.055 * pow(dye, vec3(1.0 / 2.4)) - 0.055, dye * 12.92, lessThanEqual(dye, vec3(0.0031308)));
	}
	ALBEDO = dye;
	ROUGHNESS = 0.92;
	EMISSION = dye * (0.07 + 1.35 * COLOR.a);
}
