shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://native/rendering/v4/inputs.gdshaderinc"
uniform sampler2D paint : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D patina : filter_linear_mipmap_anisotropic;
void fragment(){
	vec3 color=texture(paint,UV).rgb;
	vec3 arm=texture(patina,UV).rgb;
	vec3 rv_n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	float ridge=1.-smoothstep(.54,.94,arm.r);
	float glaze=smoothstep(.37,.79,arm.g)*WorldWetness*(.36+.59*max(0.,rv_n.y));
	// Compress only chalky enamel. Leave the letters and dark rust intact.
	float chalk=smoothstep(.32,.87,dot(color,vec3(.25,.66,.09)))*(1.-arm.b);
	ALBEDO=color*mix(vec3(1.),vec3(.68,.744,.78),chalk)*(1.-.14*glaze-.05*ridge);
	ROUGHNESS=mix(clamp(arm.g,.24,.92),.416+.13*ridge,glaze);
	METALLIC=arm.b;
	NORMAL_MAP=texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH=mix(.97,.37,smoothstep(6.,27.,length(VERTEX)));
	AO=arm.r;
	AO_LIGHT_AFFECT=.3;
	EMISSION=vec3(0.);
	#include "res://native/rendering/v4/display.gdshaderinc"
}
