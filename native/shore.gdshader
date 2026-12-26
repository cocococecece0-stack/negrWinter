shader_type spatial;
uniform sampler2D rock : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D normals : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ground_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ground_normal : hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
varying vec2 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
	vec2 uv=p*.17;
	float macro=texture(sand,p*.009).r;
	vec3 aggregate=texture(rock,uv).rgb;
	vec3 grit=texture(sand,uv*.73+vec2(.2,1.4)).rgb;
	vec3 relief=texture(normals,uv).rgb;
	float bank=smoothstep(.13,.63,macro+aggregate.r*.18);
	vec3 tint=mix(vec3(.63,.78,.67),vec3(.91,.60,.43),smoothstep(-160.,324.,p.x));
	tint=mix(tint,vec3(.91,.95,1.),smoothstep(490.,755.,-p.y));
	tint=mix(tint,vec3(.9,.77,.53),smoothstep(530.,770.,p.y));
	float pool=smoothstep(.50,.79,macro+.04*sin(p.x*.026+p.y*.041));
	float snow=smoothstep(490.,800.,-p.y)*smoothstep(.16,.63,macro+dot(relief.xy-.5,vec2(.35,-.40)));
	pool*=1.-snow;
	vec2 flow=texture(normals,p*.12+vec2(TIME*.0033,-TIME*.0023)).rg-.5;
	vec2 footprint=fwidth(p);
	flow*=1.-smoothstep(.11,.52,max(footprint.x,footprint.y));
	float soil = (1.-snow) * smoothstep(.2,.7,macro) * smoothstep(-490.,-320.,p.y);
	vec3 leaf_litter=texture(ground_color,p*.34).rgb;
	vec3 base=mix(mix(aggregate,grit,bank)*tint,leaf_litter*vec3(.68,.81,.62),soil*.92);
	relief=mix(relief,texture(ground_normal,p*.34).rgb,soil);
	ALBEDO=mix(mix(base,base*.46,pool),mix(vec3(.64,.73,.80),vec3(.87,.91,.94),grit.r),snow*.88);
	NORMAL_MAP=vec3(mix(relief.xy,vec2(.5)+flow*.14,pool),relief.z);
	NORMAL_MAP_DEPTH=mix(.80,.32,snow);
	ROUGHNESS=mix(mix(.79,.12,pool),.87,snow);
	SPECULAR=.47;
	METALLIC=0.;
}
