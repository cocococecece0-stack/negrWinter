shader_type spatial;
render_mode cull_disabled,specular_schlick_ggx;
#include "res://native/rendering/v4/inputs.gdshaderinc"
#include "res://native/rendering/wave4/sky/aurora.gdshaderinc"
uniform vec3 coat:source_color;
void fragment(){
	vec3 ray=normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
	float facing=clamp(dot(NORMAL,VIEW),0.,1.);
	float film=max(WorldWetness,rv_ice);
	float skirt=1.-smoothstep(.15,.66,(INV_VIEW_MATRIX*vec4(VERTEX,1.)).y-MODEL_MATRIX[3].y);
	ALBEDO=mix(coat,vec3(.154,.142,.125),skirt*.27);
	ROUGHNESS=mix(.264,.188,film)+.184*skirt;
	CLEARCOAT=.197;
	CLEARCOAT_ROUGHNESS=.244;
	METALLIC=.31;
	SPECULAR=.365;
	EMISSION=polar_light(ray,rv_seconds,rv_aurora)*(.164+.38*pow(1.-facing,3.))*(1.-skirt);
	vec3 rv_n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	#include "res://native/rendering/v4/display.gdshaderinc"
}
