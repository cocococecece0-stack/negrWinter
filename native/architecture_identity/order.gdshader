shader_type spatial;
#include "res://native/morozov_facades/atlas.gdshaderinc"

uniform sampler2D colour_plate : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D normal_plate : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D orm_plate : filter_linear_mipmap_anisotropic,repeat_disable;

varying flat int slot;
varying vec2 metres;
varying float cavity;

void vertex(){
	slot = int(UV2.x*8.);
	// Offset adjacent stacks by entire brick courses, never by individual faces.
	vec2 origin = MODEL_MATRIX[3].xz;
	metres = UV + floor(mod(origin,vec2(13.,7.)))*vec2(.25,0.);
	cavity = clamp(UV2.y,.45,1.);
}

void fragment(){
	int cell = slot<4 ? slot : (slot==6 ? 0 : 2);
	PlateUV addr = plate_uv(metres,cell);
	vec3 diff = plate_colour(colour_plate,addr);
	vec3 arm = plate_detail(orm_plate,addr);
	bool metal = cell==2;
	vec3 tint = vec3(1.);
	if(slot==4) tint = vec3(1.32,.94,.44);
	if(slot==5) tint = vec3(1.28,.36,.18);
	if(slot==7) tint = vec3(.22,.34,.40);
	if(slot==6) diff = mix(diff,vec3(.72,.77,.81),.74);
	ALBEDO = min(diff*tint,vec3(.85))*mix(.66,1.,cavity);
	NORMAL_MAP = plate_detail(normal_plate,addr);
	NORMAL_MAP_DEPTH = (1.-addr.mean)*(metal ? .62 : .92);
	ROUGHNESS = metal ? clamp(arm.g,.32,.84) : clamp(arm.g,.71,.91);
	if(slot==6) ROUGHNESS = .94;
	METALLIC = metal ? clamp(arm.b*(slot==5 ? .28 : 1.),0.,1.) : 0.;
	AO = arm.r*cavity;
}
