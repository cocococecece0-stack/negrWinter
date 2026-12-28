#include "res://native/living/volume.gdshaderinc"
vec3 suite_volume(sampler2DArray sheet, vec2 pane, vec2 ray, float layer, float mip) {
	vec2 entry = clamp(pane,vec2(0.),vec2(1.))*vec2(.76,.67)+vec2(.12,.19);
	vec4 h = room_exit(entry,ray);
	vec2 uv = h.xy;
	vec3 paint = vec3(1.);
	if(h.w==1.) {
		uv.x = h.x>.5 ? 1.-h.z : h.z;
		paint = vec3(.61,.59,.55)*(.61+.39*h.z);
		layer = mod(layer+3.,16.);
	} else if(h.w==2.) {
		bool ceiling = h.y<.5;
		uv.y = ceiling ? .03+.19*h.z : .98-.17*h.z;
		paint = ceiling ? vec3(.88,.92,.99) : vec3(.52,.41,.36);
	}
	vec3 interior_sample = textureLod(sheet,vec3(clamp(uv,vec2(.004),vec2(.996)),layer),mip).rgb;
	float shade = furniture(entry,ray,layer);
	return interior_sample*shade*paint+vec3(.051,.032,.019)*(1.-shade);
}
