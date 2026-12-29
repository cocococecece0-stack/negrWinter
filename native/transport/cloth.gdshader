shader_type spatial;
uniform sampler2D diff : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_disable;
void fragment() {
	// Rob Tuytel's denim is the fourth cell of the shared interior atlas.
	vec2 p = UV*vec2(7.6,4.9);
	vec2 st = vec2(.5)+(4.+504.*fract(p))/1024.;
	vec2 dx = dFdx(p)*.4921875;
	vec2 dy = dFdy(p)*.4921875;
	vec3 orm = textureGrad(arm,st,dx,dy).rgb;
	ALBEDO = vec3(.041,.034,.031)+textureGrad(diff,st,dx,dy).rgb*vec3(.67,.48,.29);
	ROUGHNESS = clamp(.95*orm.g,.62,.92);
	METALLIC = orm.b;
	AO = orm.r;
	NORMAL_MAP = textureGrad(nor_gl,st,dx,dy).rgb;
	NORMAL_MAP_DEPTH = 1.;
}
