shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D response : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float splash = 0.0;
varying float height;

void vertex() {
	height = VERTEX.y;
}
void fragment() {
	vec3 orm = texture(response, UV).rgb;
	vec3 dye = texture(pigment, UV).rgb;
	float soil = splash * (1.0 - smoothstep(0.0, 0.13, height + 0.055 * (orm.g - orm.r)));
	float foot = smoothstep(0.0, 0.023, height);
	ALBEDO = dye * mix(vec3(1.0), vec3(0.64,0.57,0.5),soil);
	NORMAL_MAP = texture(relief, UV).rgb;
	AO = orm.r * mix(0.62, 1.0, foot);
	AO_LIGHT_AFFECT = 0.34;
	ROUGHNESS = clamp(orm.g + 0.12 * soil, 0.09, 1.0);
	METALLIC = orm.b * (1.0 - 0.37 * soil);
}
