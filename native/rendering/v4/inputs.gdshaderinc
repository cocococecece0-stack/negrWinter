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

uniform vec3 rv_horizon : source_color = vec3(.37,.47,.59);
uniform vec3 rv_apex : source_color = vec3(.16,.23,.36);
uniform vec4 rv_lamps[3]; // XYZ local metres, W luminous weight
uniform vec3 rv_colors[3]; // scene-linear light colours
vec3 rv_return(vec3 rvL_site, vec3 rvL_ray, float rvL_width) {
	vec3 rvL_sum=vec3(0.);
	for(int k=0;k<3;k++){
		if(rv_lamps[k].w<=.001)continue;
		vec3 rvL_delta=rv_lamps[k].xyz-rvL_site;
		float rvL_span=max(.01,dot(rvL_delta,rvL_delta));
		vec3 rvL_lit=rvL_delta*inversesqrt(rvL_span);
		vec3 rvL_miss=rvL_ray-rvL_lit;
		rvL_miss.y*=.34;
		float rvL_area=dot(rvL_miss,rvL_miss)/(rvL_width*rvL_width+.0028);
		float rvL_lobe=1./(1.+rvL_area);
		rvL_sum+=rv_colors[k]*(rv_lamps[k].w*rvL_lobe*rvL_lobe)/(1.+.028*rvL_span);
	}
	return rvL_sum;
}
