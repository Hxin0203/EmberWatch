shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec4 deep : source_color = vec4(0.105, 0.305, 0.355, 1.0);
uniform vec4 shallow : source_color = vec4(0.31, 0.54, 0.53, 1.0);
uniform vec4 spume : source_color = vec4(0.72, 0.85, 0.78, 1.0);
varying vec2 field;

void vertex() {
	field = VERTEX.xz;
}

void fragment() {
	float t = TIME * 0.68;
	float x = field.x - (-12.7 + sin(field.y * 0.16) * 0.85);
	float wobble = sin(field.y * 2.4 - t * 2.0 + sin(field.y * 0.94 + t)) * 0.047;
	float bank = abs(x) + wobble;
	float wave = sin(8.0 * field.y - t * 4.7 + 3.5 * sin(x * 2.0 + field.y * 0.61));
	float fleck = smoothstep(0.89, 0.99, wave) * smoothstep(0.78, 1.0, sin(x * 5.0 + sin(field.y * 2.8 - t * 2.1)));
	float edge = 1.0 - smoothstep(0.02, 0.11, abs(bank - 1.39));
	float lace = (1.0 - smoothstep(0.025, 0.09, abs(bank - 1.15))) * smoothstep(-0.18, 0.7, sin(field.y * 3.6 + t));
	// Submerged braces below the playable bridge leave four curved wakes.
	vec2 pier = vec2(abs(x) - 0.84, abs(field.y) - 1.50);
	float wake = (1.0 - smoothstep(0.018, 0.090, abs(length(pier * vec2(1.0, 0.8)) - 0.28 - 0.04*sin(t*2.8))));
	float breaks = 0.35 + 0.65 * smoothstep(-0.6, 0.65, sin(field.y * 2.9 - t + 1.3 * sin(field.y * 0.78)));
	float foam = max(max(edge * breaks * 0.85, lace * 0.55), max(wake * 0.83, fleck * 0.38));
	vec3 color = mix(deep.rgb, shallow.rgb, smoothstep(0.0, 1.57, bank) * 0.82 + 0.085 * wave);
	ALBEDO = mix(color, spume.rgb, foam);
	ROUGHNESS = mix(0.38, 0.92, foam);
	SPECULAR = 0.32;
}
