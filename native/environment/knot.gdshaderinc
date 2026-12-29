#include "res://native/environment/conditions.gdshaderinc"
// Local origin is the silk knot in both of the existing lantern LODs.
// Rodrigues rotation preserves strand length, even when the player brushes it.
vec3 knot_axis(mat4 frame, float time) {
	vec2 air = world_wind;
	float phase = dot(frame[3].xz,vec2(.227,.171));
	float drive = (.0047+.0032*sin(3.65*time+phase))*(1.-.26*world_film.y);
	vec3 away = transpose(mat3(frame))*vec3(air.x,0.,air.y)*drive;
	return vec3(-away.z,0.,away.x);
}
vec3 turn_at_knot(vec3 p, vec3 arc) {
	float angle = length(arc);
	vec3 axis = arc/max(.00001,angle);
	return p*cos(angle)+cross(axis,p)*sin(angle)+axis*dot(axis,p)*(1.-cos(angle));
}
