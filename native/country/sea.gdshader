shader_type spatial;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 q;
void vertex(){
	q=VERTEX.xz;
}
void fragment(){
	vec2 a=texture(relief,q*.075+vec2(TIME*.012,0.)).rg;
	vec2 b=texture(relief,vec2(-q.y,q.x)*.19-vec2(0.,TIME*.024)).rg;
	vec2 n=(a+vec2(b.y,1.-b.x))*.5;
	float grazing=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	ALBEDO=mix(vec3(.013,.061,.075),vec3(.12,.22,.24),grazing);
	ROUGHNESS=.19;
	NORMAL_MAP=vec3(n,1.);
	NORMAL_MAP_DEPTH=.52;
}
