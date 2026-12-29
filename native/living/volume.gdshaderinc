// Unit room, Y down, +Z away from the aperture. Reuse the reciprocal
// for all slabs. Parallel rays must miss a slab if outside its footprint.
vec2 inverse_ray(vec2 d) {
	return (step(vec2(0.),d)*2.-1.)/max(abs(d),vec2(.00001));
}
vec4 room_exit(vec2 entrance, vec2 delta, vec2 inv) {
	vec2 t = (step(vec2(0.),delta)-entrance)*inv;
	float travel = clamp(min(t.x,t.y),0.,1.);
	vec2 hit = clamp(entrance+delta*travel,vec2(0.),vec2(1.));
	return vec4(hit,travel,travel>=1. ? 0. : (t.x<t.y ? 1. : 2.));
}

// Furniture is recessed from the frame and back wall. Clip against
// the room exit to prevent bleed into reveals at oblique incidence.
float furniture(vec2 p, vec2 inv, float layer, float exit_at) {
	if(exit_at<.32) return 1.;
	vec4 cabinet_seed = fract(layer*vec4(.61,.42,.31,.47));
	vec2 lo = vec2(.065+.28*step(.5,cabinet_seed.x),mix(.65,.36,step(.72,cabinet_seed.y)));
	vec2 hi = vec2(lo.x+.34+.23*cabinet_seed.w,.996);
	float front = .37+.26*cabinet_seed.z;
	vec2 a = (lo-p)*inv;
	vec2 b = (hi-p)*inv;
	vec2 enter = min(a,b);
	vec2 leave = max(a,b);
	float t = max(max(enter.x,enter.y),front);
	float end = min(min(leave.x,leave.y),min(front+.21,exit_at));
	float shade = front>=max(enter.x,enter.y) ? .39 : (enter.y>enter.x ? .73 : .16);
	return mix(1.,shade,smoothstep(.0,.016,end-t));
}
