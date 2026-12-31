// One filtered sample of the rendered deck in chart-independent metres.
// No extra viewport or screen read. The GB slope channels stay linear.
uniform sampler2D rv_loft : repeat_enable,filter_linear_mipmap;
uniform vec4 rv_sheet; // macro UV at local zero, Y of layer and deck opacity
vec3 rv_cloud_return(vec3 site, vec3 dir, float blur) {
	float reach = clamp((rv_sheet.z-site.y)/max(.095,dir.y),0.,1140.);
	vec2 uv = (site.xz+dir.xz*reach)*.00076+rv_sheet.xy;
	vec3 rvLoftTex = textureLod(rv_loft,uv,clamp(1.+blur*8.,1.,6.)).rgb;
	float cover = smoothstep(.65-rv_air.x*.40,.91-rv_air.x*.38,rvLoftTex.r);
	float silver = clamp(dot((rvLoftTex.gb-.5)*2.,rv_sun.xz)+.21,.0,1.);
	float cosine = clamp(dot(dir,rv_sun),0.,1.);
	float rim = silver*pow(cosine,5.)*(1.-CityLightPhase);
	vec3 gap = mix(rv_horizon,rv_apex,smoothstep(.02,.79,dir.y));
	vec3 cloud = mix(rv_horizon,rv_apex,.39)*(.78-.34*rv_air.x)+vec3(.46,.30,.14)*rim;
	return mix(gap,cloud,cover*(.43+.57*rv_sheet.w)*smoothstep(.018,.26,dir.y));
}
