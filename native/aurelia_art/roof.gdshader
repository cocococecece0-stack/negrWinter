shader_type spatial;
#include "res://native/environment/conditions.gdshaderinc"
uniform sampler2D timber_diff : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D timber_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D timber_nor_gl : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D intake : filter_linear_mipmap, repeat_disable;
varying flat float lane;
varying vec2 uv_m;
varying vec3 point;
void vertex() {
	lane = floor(UV.x/16.);
	uv_m = vec2(UV.x-16.*lane,UV.y);
	point = VERTEX;
}
void fragment() {
	float range_m = length(VERTEX);
	float lod = 1.-smoothstep(47.,112.,range_m);
	vec3 n = vec3(.5,.5,1.);
	float ao = 1.;
	float metal = .68;
	float roughness = .39;
	vec3 coat = vec3(.076,.087,.092);
	if(lane==1.) {
		vec2 st = vec2(uv_m.y,uv_m.x)/2.;
		vec3 wood = texture(timber_diff,st).rgb;
		vec3 arm = texture(timber_arm,st).rgb;
		vec3 normal = texture(timber_nor_gl,st).grb;
		float joint = abs(fract(uv_m.x*6.)-.5);
		float slat = 1.-smoothstep(.016,.072,joint);
		float water = smoothstep(-4.15,-2.93,uv_m.y);
		coat = wood*vec3(1.41,.982,.687)*(.93-.42*slat*lod-.31*water);
		ao = arm.r;
		n = normal;
		metal = 0.;
		roughness = clamp(arm.g,.56,.92);
	} else if(lane==3.) {
		vec3 sheet = texture(intake,uv_m).rgb;
		coat = vec3(.29,.31,.32)*(.18+.82*sheet.b);
		ao = sheet.b;
		n = vec3(sheet.xy,1.);
		roughness = .43;
	} else if(lane==2.) {
		coat = vec3(.362,.371,.352)*(.79+.21*smoothstep(.3,1.26,point.y));
		metal = .41;
		roughness = .47;
	}
	// Exposure depends on the true transformed slope. Slat recesses
	// retain moisture longer than the metal vent shrouds.
	vec3 outside = mat3(INV_VIEW_MATRIX)*NORMAL;
	float spray = clamp(dot(-outside.xz,world_wind)*.039,.0,.34);
	float cover = clamp(max(outside.y,.0)+spray+.24*(1.-ao),0.,1.);
	float film = world_film.y*cover;
	coat *= 1.-film*mix(.27,.09,metal);
	roughness *= 1.-film*mix(.41,.29,metal);
	ALBEDO = coat;
	METALLIC = metal;
	ROUGHNESS = roughness;
	AO = ao;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = .89*lod;
}
