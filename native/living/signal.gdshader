shader_type spatial;
render_mode cull_disabled;
uniform sampler2D alloy : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_gl : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D orm : filter_linear_mipmap,repeat_enable;
varying vec2 st;
varying flat float layer;
void vertex(){
	layer=floor(UV.x);
	vec3 up=abs(NORMAL.y)>.92 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT=normalize(cross(up,NORMAL));
	BINORMAL=cross(NORMAL,TANGENT);
	st=vec2(dot(VERTEX,TANGENT),dot(VERTEX,BINORMAL))*.4;
}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 rgb=texture(alloy,st).rgb;
	vec3 data=texture(orm,st).rgb;
	vec3 paint=layer<.5 ? vec3(.023,.029,.031) : (layer<1.5 ? vec3(.16,.183,.177) : (layer<2.5 ? vec3(.048,.054,.047) : (layer<3.5 ? vec3(.38,.37,.345) : vec3(.75,.393,.041))));
	float wear=smoothstep(.61,.86,data.g+.39*(1.-data.r));
	ALBEDO=mix(paint*(.76+1.46*rgb.g),vec3(.25,.181,.12),.55*wear);
	ROUGHNESS=clamp(.26+.36*data.g+.22*wear,.24,.86);
	METALLIC=(layer==1. || layer==3. ? .76 : .18)*(1.-wear);
	AO=data.r;
	NORMAL_MAP=texture(normal_gl,st).rgb;
	NORMAL_MAP_DEPTH=.32;
}
