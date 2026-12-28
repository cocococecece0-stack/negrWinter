shader_type spatial;
uniform sampler2D snow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_arm : filter_linear_mipmap, repeat_enable;
uniform float accumulation = .36;
#include "res://native/morozov_walk.gdshaderinc"

void fragment(){
	// The existing berm has U east, V south. Convert both its authored
	// tangent basis and the returned pavement normal at this boundary.
	vec2 uv = UV*.5;
	vec3 col = texture(snow,uv).rgb * vec3(.95,1.,1.07);
	vec3 bump = texture(snow_n,uv).rgb;
	vec2 arm = texture(snow_arm,uv).rg;
	float wind = texture(snow,uv*.113).g;
	float px = max(length(dFdx(UV)),length(dFdy(UV)));
	bump.g = 1.-bump.g;
	float occlusion = 1.;
	float rough = max(.63,arm.g);
	winter_path(UV,px,length(VERTEX),accumulation,vec4(.48,.12,.10,.41),wind+.16,true,
		col,rough,bump,occlusion);
	ALBEDO = col*COLOR.r;
	ROUGHNESS = rough;
	AO = occlusion*arm.r;
	NORMAL_MAP = vec3(bump.r,1.-bump.g,bump.b);
	NORMAL_MAP_DEPTH = .68;
}
