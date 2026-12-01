shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform float fade_out : hint_range(0, 1) = 0.0;
uniform bool is_forest_batch = false;
uniform float distant_woodland = 0.0;
uniform sampler2D canopy_mask : hint_default_black, filter_nearest, repeat_disable;
varying float cover;
uniform int actor_count = 0;
uniform vec4 actor_spheres[16];
varying vec3 world_point;

void vertex() {
	cover = is_forest_batch ? texelFetch(canopy_mask, ivec2(INSTANCE_ID, 0), 0).r : fade_out;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Cut only the tree or building on the sightline. Dithering keeps writing
	// depth for the surviving pixels and doesn't sort the entire forest as glass.
	if (cover > 0.001) {
		vec2 cell = floor(FRAGCOORD.xy);
		float threshold = fract(52.9829189 * fract(dot(cell, vec2(0.06711056, 0.00583715))));
		float mask = 1.0;
		if (!is_forest_batch) {
			mask = 0.0;
			vec3 ray = normalize(world_point - CAMERA_POSITION_WORLD);
			float depth = length(world_point - CAMERA_POSITION_WORLD);
			for (int i = 0; i < actor_count; i++) {
				vec3 subject = actor_spheres[i].xyz - CAMERA_POSITION_WORLD;
				float along = dot(subject, ray);
				if (along >= depth - 0.08) {
					float offset = length(subject - ray * along);
					mask = max(mask, 1.0 - smoothstep(actor_spheres[i].w * 0.7, actor_spheres[i].w, offset));
				}
			}
		}
		if (threshold < cover * mask) { discard; }
	}
	vec3 ridge = COLOR.rgb * vec3(0.66, 0.76, 0.78) + vec3(0.014, 0.026, 0.030);
	ALBEDO = mix(COLOR.rgb, ridge, distant_woodland);
	EMISSION = COLOR.rgb * UV2.x;
	ROUGHNESS = 0.94;
}
