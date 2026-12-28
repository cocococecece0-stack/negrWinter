shader_type spatial;
#include "res://assets/noctis/flux.gdshaderinc"
varying vec3 site;

void vertex() {
	site = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(16000.,0.,0.);
}
uniform sampler2D diff : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec3 map = texture(arm,UV).rgb;
	bool silhouette = COLOR.b<.8;
	ALBEDO = silhouette ? COLOR.rgb : texture(diff,UV).rgb;
	NORMAL_MAP = texture(nor_gl,UV).rgb;
	NORMAL_MAP_DEPTH = silhouette ? 0. : .89;
	ROUGHNESS = silhouette ? .87 : clamp(map.g,.17,.94);
	METALLIC = silhouette ? 0. : map.b;
	AO = COLOR.a*(silhouette ? 1. : map.r);
	AO_LIGHT_AFFECT = .52;
	EMISSION = ALBEDO*amber_bounce(site,mat3(INV_VIEW_MATRIX)*NORMAL)*AO*(1.-.61*METALLIC);
}
