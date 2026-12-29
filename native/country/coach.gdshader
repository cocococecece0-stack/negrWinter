shader_type spatial;
#include "res://native/environment/conditions.gdshaderinc"
uniform sampler2D plate : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D orm : repeat_enable,filter_linear_mipmap_anisotropic;
varying vec2 metres;
varying flat float code;
void vertex(){
	vec3 up=abs(NORMAL.y)>.93?vec3(0.,0.,-1.):vec3(0.,1.,0.);
	TANGENT=normalize(cross(up,NORMAL));
	BINORMAL=cross(NORMAL,TANGENT);
	metres=vec2(dot(VERTEX,TANGENT),dot(VERTEX,BINORMAL))*.5;
	code=UV.x;
}
void fragment(){
	vec3 surface=texture(orm,metres).rgb;
	vec3 paint=texture(plate,metres).rgb;
	ALBEDO=pow(COLOR.rgb,vec3(2.2))*(.68+paint*.95);
	NORMAL_MAP=texture(relief,metres).rgb;
	NORMAL_MAP_DEPTH=.47;
	AO=surface.r;
	METALLIC=code==1.?.79:.19;
	ROUGHNESS=code==2.?.097:mix(.32,.57,surface.g)-world_film.y*.14;
	if(code==3.) EMISSION=COLOR.rgb*1.35;
}
