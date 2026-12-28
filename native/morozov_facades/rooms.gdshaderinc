// Sixteen rectilinear projections of CC0 panoramas. Negative keys select
// shops, positive keys select residential interiors. No screen-space copy.
#include "res://native/living/suite.gdshaderinc"
uniform sampler2DArray room_sheet : source_color, filter_linear_mipmap, repeat_disable;
vec3 interior_at(vec2 aperture, vec2 slope, float seed, float texel_m, float close) {
	float id = (seed<0. ? 0. : 8.)+floor(fract(abs(seed)*13.73)*8.);
	float mip = clamp(log2(max(1.,texel_m*171.)),.3,5.);
	return suite_volume(room_sheet,vec2(aperture.x,1.-aperture.y),slope*vec2(-.87,1.07)*close,id,mip);
}
