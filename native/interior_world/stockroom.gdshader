shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D response : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float warmth = 0.0;
uniform bool far_tier = false;
void fragment(){
	if (!FRONT_FACING) NORMAL=-NORMAL;
	vec3 base=texture(colour,UV).rgb;
	vec3 orm=texture(response,UV).rgb;
	ALBEDO=base*mix(vec3(1.),vec3(1.,.89,.76),warmth);
	ROUGHNESS=clamp(orm.g,.115,.96);
	METALLIC=orm.b;
	AO=clamp(orm.r*UV2.x,.16,1.);
	AO_LIGHT_AFFECT=.38;
	if (!far_tier){
		NORMAL_MAP=texture(relief,UV).rgb;
		NORMAL_MAP_DEPTH=1.-smoothstep(5.,13.,length(VERTEX));
	}
}
