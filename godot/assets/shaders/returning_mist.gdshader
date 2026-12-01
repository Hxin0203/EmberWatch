shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 shadow_tint : source_color = vec4(0.21, 0.235, 0.32, 1.0);
uniform vec4 crest_tint : source_color = vec4(0.62, 0.58, 0.60, 1.0);
uniform float mass : hint_range(0.0,1.0) = 1.0;
uniform float front_radius = 16.0;
varying vec3 field;

float hash21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise2(vec2 p) {
	vec2 g = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(g), hash21(g + vec2(1., 0.)), f.x),
		mix(hash21(g + vec2(0., 1.)), hash21(g + 1.), f.x), f.y);
}

void vertex() {
	field = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wind = vec2(TIME * 0.33, TIME * -0.12);
	float roll = noise2(field.xz * 0.26 + wind);
	float veil = noise2(field.xz * 0.54 - wind * 0.6 + field.y * 0.22);
	float eddy = noise2(field.xz * 0.95 + wind + vec2(veil * 1.7, field.y * 0.38));
	float distance_to_front = length(field.xz) - front_radius + (roll - 0.5) * 3.3 + (veil - 0.5) * 1.5 - 0.38 * field.y;
	float rim = smoothstep(-1.5, 0.95, distance_to_front) * (1.0 - smoothstep(2.3, 6.3, distance_to_front));
	float crest = 0.55 + 2.5 * roll + 0.65 * veil;
	float density = rim * (1.0 - smoothstep(crest * 0.57, crest + 0.55, field.y));
	density *= smoothstep(0.10, 0.78, 0.56 * veil + 0.44 * eddy);
	float light = smoothstep(0.15, 2.8, field.y + (eddy - 0.5) * 1.7);
	ALBEDO = mix(shadow_tint.rgb, crest_tint.rgb, light);
	ALPHA = (1.0 - exp(-0.52 * density)) * mass;
}
