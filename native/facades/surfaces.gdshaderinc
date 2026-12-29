// One UV period in metres. Layer order and native scan widths in sources.json.
// Albedo is sRGB. Alpha is linear cavity occlusion, not transparency. The
// second array stores tangent XY and roughness without colour conversion.
#include "res://native/living/suite.gdshaderinc"
uniform sampler2DArray plate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray finish_map : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray rooms : source_color, repeat_disable, filter_linear_mipmap;
#include "res://native/environment/conditions.gdshaderinc"
uniform float rain = 0.;
// The switch requests a preset. Water really arrives and drains on the shared clock.
float retained_film() { return min(1.,world_film.y+.083*rain*world_film.x); }

float repeat_metres(float layer) {
	if(layer==0.) return 1.9;
	if(layer==1.) return 1.27;
	if(layer==2.) return 1.;
	if(layer==3.) return 2.;
	if(layer==4.) return 2.43;
	if(layer==5.) return 3.;
	return layer==6. ? 1.2 : 1.7;
}

vec3 room_plate(vec2 pane, vec2 slope, float id) {
	float mip = clamp(log2(max(1.,length(fwidth(pane))*355.)),.3,6.);
	return suite_volume(rooms,pane,slope*2.32,id,mip);
}
