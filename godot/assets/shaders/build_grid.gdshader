shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec2 pointer_xz;
uniform float cell_size = 2.0;
uniform float camp_limit = 10.15;
uniform vec4 ink : source_color = vec4(0.99, 0.88, 0.61, 0.8);
varying vec2 ground_xz;

void vertex() {
	ground_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 cell = ground_xz / cell_size;
	vec2 center = floor(cell + 0.5);
	vec2 edges = abs(fract(cell) - vec2(0.5));
	vec2 pixels = edges / max(fwidth(cell), vec2(0.0001));
	float stroke = 1.0 - smoothstep(0.3, 1.35, min(pixels.x, pixels.y));
	float radius = distance(ground_xz, pointer_xz) / cell_size;
	float fade = 1.0 - smoothstep(1.0, 5.0, radius);
	if (length(center * cell_size) > camp_limit || max(abs(center.x), abs(center.y)) < 1.5 || fade * stroke < 0.006) {
		discard;
	}
	ALBEDO = ink.rgb;
	ALPHA = ink.a * stroke * fade;
}
