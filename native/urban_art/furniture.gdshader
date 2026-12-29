shader_type spatial;
// Non-overlapping source UVs, padded 498 px islands, Cycles contact in UV2.y.
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic, repeat_disable;
varying float contact;
void vertex(){
	contact = (.63+.37*smoothstep(.0,.17,VERTEX.y))*UV2.y;
}
void fragment(){
	vec3 arm = texture(surface_map,UV).rgb;
	ALBEDO = texture(colour,UV).rgb;
	NORMAL_MAP = texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH = .84;
	AO = arm.r*contact;
	AO_LIGHT_AFFECT = .37;
	ROUGHNESS = clamp(arm.g,.16,.96);
	METALLIC = arm.b;
}
