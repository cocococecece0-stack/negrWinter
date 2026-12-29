uniform vec4 surface_hits[4];
// A compact, dispersive wave packet with a trailing trough. No feedback
// buffer or screen-space pass. Keep the same phase across tile boundaries.
vec2 contact_slope(vec2 p, vec4 hit) {
	vec2 d = p-hit.xy;
	float age = hit.z;
	float r = length(d);
	float phase = r-age*1.86;
	float fade = (1.-smoothstep(1.1,2.2,age))*smoothstep(0.,.056,age);
	float pulse = sin(phase*26.)*exp(-6.8*abs(phase));
	return d/max(.031,r)*pulse*fade*.128*hit.w/(1.+r*.51);
}

// Mirror the real source in the closest masonry wall. At this speed
// a 2.2 s packet cannot reach both banks. Skip the echo outside its cone.
vec2 bank_return(vec2 p, vec4 hit) {
	vec2 image_at = vec2(hit.x,sign(p.y)*20.-hit.y);
	vec2 distance_m = image_at-p;
	float reach = hit.z*1.86+.68;
	if (dot(distance_m,distance_m)>reach*reach) return vec2(0.);
	return contact_slope(p,vec4(image_at,hit.z,hit.w*.47));
}

float deck_exposure(vec2 p, vec2 centre) {
	vec2 hull = abs(p-centre)-vec2(2.19,2.07);
	return smoothstep(-.04,.17,max(hull.x,hull.y));
}

float rain_exposure(vec2 p) {
	float x = mod(p.x+50.,100.)-50.;
	return smoothstep(3.88,4.21,abs(x))*smoothstep(0.,.62,10.-abs(p.y));
}
