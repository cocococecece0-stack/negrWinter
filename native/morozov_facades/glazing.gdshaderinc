#include "rooms.gdshaderinc"
// The two CC0 panoramas are used only in the glass. They never replace the
// scene sky or depend on a screen copy. X wraps, V stays inside its own row.
uniform sampler2D reflection : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D water_spots : filter_linear_mipmap, repeat_enable;

vec3 winter_reflection(vec3 ray, float night, float lod) {
	vec2 st = vec2(atan(ray.z,ray.x)*.15915494+.5,
		.25-.15915494*asin(clamp(ray.y,-.999,.999)));
	st.y = clamp(st.y,.035,.465)+night*.5;
	vec3 view = textureLod(reflection,st,lod).rgb;
	float mono = dot(view,vec3(.28,.60,.12));
	vec3 glass_tone = mix(vec3(.80,.97,1.13),vec3(.33,.48,.79),night);
	return mix(vec3(mono),view,.36)*glass_tone;
}
