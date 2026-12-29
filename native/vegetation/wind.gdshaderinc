#include "res://native/vegetation/response.gdshaderinc"
global uniform vec4 flora_wind;
global uniform vec4 flora_weather;
global uniform vec4 flora_body;
global uniform vec4 flora_trail1;
global uniform vec4 flora_trail2;
global uniform vec4 flora_trail3;
global uniform vec4 flora_trail4;

vec3 bend_species(vec3 local, mat4 model, float flex, float contact, vec4 form) {
	vec3 p = (model*vec4(local,1.)).xyz;
	vec3 offset = p-flora_body.xyz;
	float d2 = dot(offset,offset);
	if (d2>=8100.) return local;
	float detail = 1.-smoothstep(100.,784.,d2);
	vec2 delta = breeze(p,model[3].xyz,flora_wind,flora_weather,form,detail)*flex;
	if (d2<49.) {
		// A sampled, damped impulse. A small negative tail gives one rebound.
		vec2 push = .74*brush(p,flora_body)+.43*brush(p,flora_trail1)
			+.24*brush(p,flora_trail2)+.075*brush(p,flora_trail3)
			-(flora_trail4.w<0. ? .83 : form.w)*brush(p,flora_trail4);
		// Compress the blade under the foot, then let the tip follow
		// the trailing samples back up. Zero artist weight pins roots.
		float crush = min(1.,dot(push,push)*5.4);
		local.y -= min(max(local.y,0.)*.42,contact*.31*crush);
		delta += contact*(1.+.14*flora_wind.w)*push;
	}
	// Never consume more than half of the measured 68 cm root clearance.
	delta *= .34*inversesqrt(max(.1156,dot(delta,delta)));
	delta *= 1.-smoothstep(2304.,8100.,d2);
	// Pull horizontal metres back through the instance yaw and nonuniform scale.
	vec2 x = model[0].xz;
	vec2 z = model[2].xz;
	float det = x.x*z.y-x.y*z.x;
	if (abs(det)>.00001) local.xz += vec2(delta.x*z.y-delta.y*z.x,x.x*delta.y-x.y*delta.x)/det;
	return local;
}

vec3 bend_plant(vec3 local, mat4 model, float flex, float contact) {
	return bend_species(local,model,flex,contact,TREE_RESPONSE);
}
