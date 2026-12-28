// Local coordinates in a unit room. Y grows down, Z goes away from the
// glass. The first positive exit chooses a face, including at grazing angles.
vec4 room_exit(vec2 entrance, vec2 delta) {
	vec2 edge = mix(entrance,1.-entrance,step(vec2(0.),delta));
	vec2 t = edge/max(abs(delta),vec2(.00001));
	float travel = min(min(t.x,t.y),1.);
	return vec4(entrance+delta*travel,travel,travel>=1. ? 0. : (t.x<t.y ? 1. : 2.));
}

// Furniture sits in front of the wall. Intersect a second, smaller solid
// for a sideboard, work bench or partition. The top and ends occlude too.
float furniture(vec2 p, vec2 d, float layer) {
	float side = step(.5,fract(layer*.61));
	float height = mix(.65,.36,step(.72,fract(layer*.42)));
	vec3 lo = vec3(.06+.29*side,height,.37+.26*fract(layer*.31));
	vec3 hi = vec3(lo.x+.34+.23*fract(layer*.47),.996,lo.z+.21);
	vec3 inv = (step(vec3(0.),vec3(d,1.))*2.-1.)/max(abs(vec3(d,1.)),vec3(.00001));
	vec3 a = (lo-vec3(p,0.))*inv;
	vec3 b = (hi-vec3(p,0.))*inv;
	vec3 first = min(a,b);
	vec3 last = max(a,b);
	float t = max(max(first.x,first.y),first.z);
	float end = min(min(last.x,last.y),last.z);
	float face = t==first.y ? .73 : (t==first.x ? .16 : .39);
	return mix(1.,face,smoothstep(-.008,.008,end-t));
}
