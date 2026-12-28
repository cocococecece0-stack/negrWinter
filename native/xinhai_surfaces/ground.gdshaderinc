#include "res://native/xinhai_surfaces/weather.gdshaderinc"
// Normal XY is stored in the +X,+Z frame in these helpers. OpenGL +Y is
// the negative image V direction. Transform the normal when reorienting UVs.
struct Ground {
	vec3 albedo;
	vec2 tilt;
	float ao;
	float rough;
	float alloy;
};

uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D soil_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D soil_r : repeat_enable, filter_linear_mipmap;
uniform sampler2D cast_stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cast_stone_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cast_stone_arm : repeat_enable, filter_linear_mipmap;

vec2 xh_slope(vec2 rg) {
	return (rg-.5)*vec2(2.,-2.);
}

float xh_luma(vec3 rgb) {
	return dot(rgb,vec3(.2126,.7152,.0722));
}

void xh_deposit(inout Ground stone, vec2 p, float trap, float joint, float near) {
	vec2 st = p/3.15;
	vec3 dirt = texture(soil,st).rgb;
	float grit = 1.-smoothstep(.075,.207,xh_luma(dirt));
	float cover = near*smoothstep(.37,1.05,(.19+.8*grit)*(trap+.56*joint));
	stone.ao *= 1.-.27*cover;
	stone.albedo = mix(stone.albedo,dirt*vec3(.63,.67,.62),cover);
	if (cover>.005) {
		stone.rough = mix(stone.rough,texture(soil_r,st).r,cover);
		stone.tilt = mix(stone.tilt,.79*xh_slope(texture(soil_n,st).rg),cover);
	}
}

void xh_dampen(inout Ground stone, vec2 wet, float porous) {
	float liquid = wet.y;
	stone.albedo *= 1.-porous*wet.x*vec3(.48,.46,.41);
	stone.rough = mix(stone.rough,max(.235,stone.rough*.51),wet.x);
	stone.rough = mix(stone.rough,.103,liquid);
	stone.tilt *= (1.-.33*wet.x)*(1.-.94*liquid);
}

// One moulded course. Sample between the photographed formwork joints
// at 2.1023 m/tile. Leave reveals between individual precast stones.
Ground xh_precast(vec2 metres, vec2 dx, vec2 dy, float pixel, bool swap_axes) {
	float unit = floor(metres.x/1.25);
	float along = mod(metres.x,1.25);
	float seed = xh_hash(vec2(unit,swap_axes ? 7. : 13.));
	vec2 uv = vec2(.22+along/2.1023, .163+floor(seed*6.)/7.+metres.y/2.1023);
	vec3 tint = textureGrad(cast_stone,uv,dx/2.1023,dy/2.1023).rgb;
	vec2 tilt = xh_slope(textureGrad(cast_stone_n,uv,dx/2.1023,dy/2.1023).rg);
	vec2 arm = textureGrad(cast_stone_arm,uv,dx/2.1023,dy/2.1023).rg;
	float end = min(along,1.25-along);
	float seam = (1.-smoothstep(.002,.009+pixel,end))*(1.-smoothstep(.012,.105,pixel));
	tilt.x += sign(.625-along)*seam*.39;
	tint *= vec3(.94,.99,1.02)*(.86+.22*seed)*(1.-.66*seam);
	return Ground(tint,swap_axes ? tilt.yx : tilt,arm.x*(1.-.46*seam),arm.y,0.);
}
