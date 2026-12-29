shader_type spatial;
#include "res://native/environment/conditions.gdshaderinc"
uniform sampler2D metal : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D metal_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D cast_stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cast_stone_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cast_stone_arm : repeat_enable, filter_linear_mipmap;
uniform bool raining;
varying vec2 chart;
void vertex() {
	vec2 origin = MODEL_MATRIX[3].xz - vec2(12000.,0.);
	chart = UV + fract(dot(origin,vec2(.173,.357)))*vec2(.22,.286);
}
void fragment() {
	bool kerb = COLOR.b>.75;
	float ao = mix(.27,1.,COLOR.r);
	vec3 tint;
	vec3 arm;
	vec3 n;
	if (kerb) {
		tint = texture(cast_stone,chart).rgb*vec3(.86,.91,.98);
		arm = texture(cast_stone_arm,chart).rgb;
		n = texture(cast_stone_n,chart).rgb;
		METALLIC = 0.;
		ROUGHNESS = mix(clamp(arm.g,.79,.95),clamp(arm.g,.44,.58),world_film.y);
	} else {
		bool bed = COLOR.g<.2;
		bool key = COLOR.g>.2 && COLOR.g<.8;
		arm = texture(metal_arm,chart).rgb;
		n = texture(metal_n,chart).rgb;
		float rust = smoothstep(.6,.94,arm.g+.26*(1.-ao));
		tint = (key ? vec3(.43,.27,.121) : vec3(.083,.101,.097))*(.67+1.6*texture(metal,chart).g);
		tint = bed ? vec3(.012,.014,.012) : mix(tint,vec3(.205,.065,.023),.67*rust);
		METALLIC = bed ? 0. : .86*(1.-rust);
		ROUGHNESS = bed ? .78 : mix(key ? .27 : .42,.87,rust);
		ROUGHNESS *= 1.-.33*world_film.y;
	}
	ALBEDO = tint*mix(.75,1.,ao)*(1.-.27*world_film.y);
	NORMAL_MAP = n;
	AO = ao*arm.r;
}
