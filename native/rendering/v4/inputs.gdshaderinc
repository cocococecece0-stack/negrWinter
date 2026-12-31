// Local material contract. No dependency on project-global registration.
uniform float WorldWetness = 0.;
uniform float SnowCover = 0.;
uniform vec2 WindVector = vec2(0.);
uniform float CityLightPhase = 0.;
uniform float RewindPhase = 0.;
uniform vec3 rv_sun = vec3(.0,1.,0.);
uniform vec3 rv_tint = vec3(1.,.51,.22);
uniform vec4 rv_air = vec4(.0);
uniform int rv_city = 0;
uniform float rv_ice = 0.;
uniform vec4 rv_foot = vec4(0.);
uniform vec4 rv_vehicle = vec4(0.);
uniform int rv_debug = 0;
uniform float rv_exposure=1.;
float rv_seed(vec2 x) {
	vec3 h = fract(vec3(x.xyx)*vec3(.1031,.103,.0973));
	h += dot(h, h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}
uniform float rv_aurora=0.;
uniform float rv_seconds=0.;
uniform float rv_under=0.;
