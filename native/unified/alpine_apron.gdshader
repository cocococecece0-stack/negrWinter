shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
// Atlas arena's far apron ONLY. Near terrain and collisions are unchanged.
// The two already-loaded coastal scans retain authoured world scale on slopes.
uniform sampler2D bed : source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
varying vec3 metric;
varying vec3 slope;
void vertex(){
	metric=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	slope=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float field(vec2 p) { return dot(texture(bed,p).rgb,vec3(.28,.61,.11)); }
void fragment(){
	vec3 n=normalize(slope);
	vec2 broad=metric.xz*.0018+vec2(metric.y*.00075,-metric.y*.0012);
	float cirque=field(broad);
	// Rock layers follow an oblique dip through the mountain instead of
	// sliding horizontally as the camera climbs. Match the close survey's
	// sheltered powder to a much drier, exposed windward face.
	vec2 strata=vec2(dot(metric.xz,vec2(.74,-.67))*.010,
		metric.y*.018+dot(metric.xz,vec2(.0045,.002)));
	vec3 bedding=texture(bed,strata).rgb;
	float bench=texture(grain,broad.yx+vec2(.23,.54)).g;
	float lee=dot(n,vec3(-.38,0.,.92));
	float carry=clamp((n.y-.58)*2.95+lee*.23+(cirque-.4)*.29+(bench-.5)*.21,0.,1.);
	float north=1.-smoothstep(-650.,1150.,metric.z);
	float snow=smoothstep(.18,.86,carry)*mix(.10,.98,north);
	vec3 basalt=mix(vec3(.112,.125,.155),vec3(.243,.253,.264),clamp(cirque*1.2,0.,1.));
	basalt*=.76+.48*dot(bedding,vec3(.25,.62,.13));
	float gully=smoothstep(.25,.7,bench)*max(0.,lee)*.15;
	vec3 firn=mix(vec3(.526,.608,.695),vec3(.746,.78,.797),clamp(bench+.18*lee,0.,1.));
	ALBEDO=mix(basalt,firn,snow)*(1.-gully);
	ROUGHNESS=mix(.83,.92,snow);
	SPECULAR=mix(.26,.16,snow);
}
