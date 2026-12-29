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

float rain_exposure(vec2 p) {
	float x = mod(p.x+50.,100.)-50.;
	return smoothstep(3.88,4.21,abs(x))*smoothstep(0.,.62,10.-abs(p.y));
}
