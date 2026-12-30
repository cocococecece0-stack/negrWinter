shader_type spatial;
render_mode cull_disabled;
uniform sampler2D street : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D street_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D street_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pier : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pier_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pier_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wetness;
uniform vec3 shift;
varying vec3 pos;
varying vec3 slope;

void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz+shift;
	slope=NORMAL;
	vec3 axis=abs(NORMAL.x)>.83?vec3(0.,0.,1.):vec3(1.,0.,0.);
	BINORMAL=normalize(cross(axis,NORMAL));
	TANGENT=normalize(cross(NORMAL,BINORMAL));
}
void fragment(){
	float code=round(COLOR.r*10.);
	vec2 t=UV/3.;
	vec2 g=pos.xz/3.;
	float metal=0.;
	float snow=COLOR.g;
	vec2 n;
	vec3 base,ar;
	float pool=0.;
	if(code==1. || code==2.){
		base=texture(street,t).rgb;
		ar=texture(street_arm,t).rgb;
		n=texture(street_n,t).rg;
		if(code==1.){
			float lane=abs(UV.x-6.);
			float width=.056+min(.23,fwidth(UV.x));
			float band=(1.-smoothstep(.04,width,abs(lane-5.38)))+(1.-smoothstep(.04,width,lane))*step(.45,fract(UV.y/7.));
			vec3 grit=texture(gravel,g).rgb;
			float edge=smoothstep(4.92,6.06,lane+grit.g*.54);
			float tyre=1.-smoothstep(.11,.36,abs(abs(lane-2.68)-.79));
			pool=tyre*.47;
			base=mix(base,grit,edge*.7)*(1.-tyre*.19);
			base=mix(base,vec3(.59,.54,.4),band*(.32+ar.g*.51));
			snow*=.06+edge*.62+.21*(1.-tyre)*smoothstep(.03,.18,grit.g);
		}else{
			float ties=step(.62,fract(UV.y/.625))*step(abs(UV.x-2.5),1.23);
			base=mix(texture(gravel,g).rgb*.57,base*vec3(.62,.4,.23),ties);
			snow*=.22;
		}
	}else if(code==3. || code==6.){
		vec2 m=vec2(UV.x,UV.y)/1.3;
		float track=code==3.?1.-smoothstep(.10,.43,abs(abs(UV.x-COLOR.b*8.)-.87)):0.;
		vec3 earth=texture(mud,m).rgb;
		pool=clamp(.16+track*.47+earth.g,.12,.84);
		base=mix(texture(gravel,g).rgb,earth,pool);
		ar=mix(texture(gravel_arm,g).rgb,texture(mud_arm,m).rgb,pool);
		n=mix(texture(gravel_n,g).rg,texture(mud_n,m).rg,pool);
		snow*=clamp(.81-pool+.29*earth.g,.03,.84);
	}else if(code==4.){
		base=texture(pier,t).rgb;
		ar=texture(pier_arm,t).rgb;
		n=texture(pier_n,t).rg;
		snow*=.36*max(0.,slope.y);
	}else{
		base=texture(steel,t).rgb;
		ar=texture(steel_arm,t).rgb;
		n=texture(steel_n,t).rg;
		metal=.74;
		if(code==7.){ base=vec3(.72,.24,.049); metal=.09; }
		snow*=.17*max(0.,slope.y);
	}
	float wet=max(wetness*(1.-snow),1.-smoothstep(-32.66,-31.52,pos.y));
	ALBEDO=mix(base,vec3(.48,.53,.56),snow)*(1.-wet*(.21+.25*pool));
	NORMAL_MAP=vec3(n,1.);
	NORMAL_MAP_DEPTH=1.-smoothstep(70.,173.,length(VERTEX));
	AO=ar.r;
	ROUGHNESS=mix(clamp(ar.g,.66,.94),.36,metal)*(1.-wet*(.37+pool*.39));
	METALLIC=metal;
}
