// Metres relative to the Xinhai hub. Evaluate the same wave phases on
// neighbouring strips. Return elevation and its two analytic derivatives.
vec3 swell(vec2 p, float time) {
	vec2 a = vec2(.73, .34);
	vec2 b = vec2(-.48, 1.11);
	vec2 phase = vec2(dot(p,a), dot(p,b)) + vec2(-1.71, 2.26)*time;
	vec2 h = vec2(.018, .009);
	vec2 slope = h * cos(phase);
	return vec3(dot(h, sin(phase)), a*slope.x + b*slope.y);
}

// A fresh, off-centre impact each cycle. Constrain the decaying annulus to
// its own cell so its edge never gets cut off by a neighbouring drop.
vec2 impact(vec2 p, float time) {
	vec2 id = floor(p);
	vec3 h = fract(vec3(id.xyx) * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	float cycle = time + fract((h.x + h.z) * h.y);
	float age = fract(cycle);
	vec2 center = .26 + .48 * fract((h.xx+h.yz)*h.zy + floor(cycle)*vec2(.432,.197));
	vec2 v = fract(p) - center;
	float r = length(v);
	float wave = r - .227 * sqrt(age);
	float strength = sin(wave * 112.) * exp(-45. * abs(wave));
	return v * (strength * (1.-age) * smoothstep(0.,.03,age) / max(r,.008));
}

vec2 capillaries(vec2 p, float time, float pixel, bool fine) {
	vec2 drift = vec2(sin(.74*p.y+.92*time), cos(.51*p.x-.71*time));
	vec2 q = p + .19*drift;
	vec2 a = vec2(3.83, 1.97);
	vec2 b = vec2(-2.23, 6.93);
	vec2 c = vec2(8.7, -10.43);
	vec3 phase = vec3(dot(a,q), dot(b,q), dot(c,q)) + vec3(-3.5,4.21,-6.1)*time;
	vec3 strength = cos(phase) * vec3(.0051, .0021, .00104);
	vec2 slope = a*strength.x + b*strength.y + c*strength.z;
	vec2 fine_phase = vec2(dot(p,vec2(17.9,13.1)), dot(p,vec2(-14.7,31.5)));
	fine_phase += 1.3*sin(phase.yz) + time*vec2(-7.4,8.9);
	slope += .009 * cos(fine_phase) * (1.-smoothstep(.028,.132,pixel));
	if (fine && pixel < .072) {
		slope += .0045 * sin(2.31*fine_phase.yx + drift) * (1.-smoothstep(.016,.072,pixel));
	}
	return slope * (1.-smoothstep(.089,.38,pixel));
}
