shader_type spatial;

varying vec2 field;

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 v = vec4(dot(i, vec2(127.1,311.7)), dot(i+vec2(1,0), vec2(127.1,311.7)),
		dot(i+vec2(0,1), vec2(127.1,311.7)), dot(i+vec2(1,1), vec2(127.1,311.7)));
	v = fract(sin(v) * 43758.5453);
	return mix(mix(v.x,v.y,f.x), mix(v.z,v.w,f.x), f.y);
}

void vertex() {
	field = VERTEX.xz;
}

void fragment() {
	vec2 p = field;
	vec3 moss = vec3(0.23, 0.31, 0.20);
	vec3 fern = vec3(0.43, 0.47, 0.28);
	float wash = noise2(p * 0.24) * 0.65 + noise2(p * vec2(1.3,0.47)) * 0.35;
	vec3 grass = mix(moss, fern, smoothstep(0.05, 0.94, wash));
	float path = min(abs(p.x - sin(p.y * 0.15) * 0.6), abs(p.y - sin(p.x * 0.17) * 0.45));
	float yard = length(p * vec2(1, 1.10));
	float trail = 1.0-smoothstep(0.95,2.0,path + noise2(p*1.7) * 0.74);
	float clearing = 1.0-smoothstep(5.2, 9.6, yard + noise2(p*0.75)*1.3);
	float grain = noise2(p * vec2(23,29));
	vec3 dirt = mix(vec3(0.39, 0.31, 0.20), vec3(0.57,0.47,0.31), wash);
	float bank = 1.0-smoothstep(1.05,2.4,abs(p.x + 12.7 - sin(p.y*0.16)*0.85));
	vec3 ink = mix(grass, dirt, max(max(clearing,trail),bank*0.9));
	float fleck = step(0.89, noise2(p * vec2(4.0,1.9)));
	ALBEDO = ink + (grain-0.5)*0.045 + fleck*vec3(0.075,0.040,0.012);
	ROUGHNESS = 0.97;
}
