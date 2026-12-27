shader_type spatial;
// HX-07 uses one draw surface. The integer part of U is the finish
// from hx07.py. UVs span .29 units per metre in the tangent plane.
uniform sampler2D steel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D steel_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D steel_arm : repeat_enable, filter_linear_mipmap;
varying flat float finish;
varying vec2 plate;
varying vec3 enamel;

void vertex(){
	finish = floor(UV.x);
	plate = vec2(fract(UV.x),UV.y) / (.29 * 2.5);
	enamel = COLOR.rgb;
}

void fragment(){
	vec3 coat = texture(steel,plate).rgb;
	vec3 orm = texture(steel_arm,plate).rgb;
	bool rubber = finish==10. || finish==1.;
	bool bare = finish==2. || finish==3.;
	bool lit = finish==6. || finish==8.;
	float wear = smoothstep(.56,.84,orm.g+.34*(1.-orm.r));
	float exposed = (rubber || bare || lit || finish==7.) ? 0. : .29*wear;
	vec3 pigment = mix(enamel,vec3(.39,.36,.31),exposed);
	ALBEDO = pigment * mix(1.,clamp(.69+2.25*coat.g,.68,1.41),rubber ? .31 : .87);
	NORMAL_MAP = texture(steel_n,plate).rgb;
	NORMAL_MAP_DEPTH = (lit || finish==7.) ? .03 : (rubber ? .18 : .48);
	AO = orm.r;
	METALLIC = rubber ? .015 : (bare ? .79 : .18 + exposed);
	ROUGHNESS = clamp((rubber ? .69 : (bare ? .31 : .43)) + .49*(orm.g-.5),.19,.88);
	if (finish==7.) ROUGHNESS = .14;
	if (lit) EMISSION = enamel * 1.7;
}
