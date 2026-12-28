// Coordinates relative to the garden / yard cell. Dimensions come from
// the existing particle collision boxes. Feather only the wet ground,
// droplets stop at the roof, even on the compatibility particle path.
float xh_box(vec2 p, vec2 half_size, float softness) {
	vec2 d = abs(p)-half_size;
	return 1.-smoothstep(-softness,softness,max(d.x,d.y));
}

float xh_garden_exposure(vec2 p) {
	vec2 q = abs(p+vec2(20.,0.));
	float tea = xh_box(q,vec2(7.06,7.305),.59);
	float wing = xh_box(q-vec2(12.,7.),vec2(3.01,2.45),.47);
	return 1.-max(tea,wing);
}

float xh_yard_exposure(vec2 p) {
	return 1.-xh_box(vec2(p.x+20.,abs(p.y)-7.),vec2(13.55,3.295),.52);
}

float xh_stop_exposure(vec2 p) {
	float stop = min(abs(p.y-32.),abs(abs(p.y)-300.));
	return 1.-xh_box(vec2(p.x-8.,stop),vec2(5.5,6.6),.82);
}
