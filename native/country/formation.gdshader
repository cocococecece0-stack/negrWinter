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
uniform sampler2D drift : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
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
	vec3 snow_color=vec3(.48,.53,.56);
	// Broader density and crown wear use a rotated aerial scan rather
	// than copying the road strip down its length.
	float stain=.45;
	if(code<3.5 || code==6.){
		vec2 site=mat2(vec2(.6,-.8),vec2(.8,.6))*pos.xz;
		vec3 windrow=texture(drift,site/80.).rgb;
		stain=smoothstep(.26,.72,windrow.g);
		snow_color=windrow*vec3(.82,.89,.96);
	}
	if(code==1. || code==2.){
		base=texture(street,t).rgb;
		ar=texture(street_arm,t).rgb;
		n=texture(street_n,t).rg;
		if(code==1.){
			float lane=abs(UV.x-6.);
			float width=.056+min(.23,fwidth(UV.x));
			float band=(1.-smoothstep(.04,width,abs(lane-5.38)))+(1.-smoothstep(.04,width,lane))*step(.45,fract(UV.y/7.));
			vec3 grit=texture(gravel,g).rgb;
			float coarse=texture(gravel_arm,g).r;
			float edge=smoothstep(4.96,6.04,lane+grit.g*.64+.39*stain-.29*coarse);
			float along=UV.y*.153;
			float bias=.12*sin(along)+.063*sin(along*.39);
			float tyre=1.-smoothstep(.08,.42,abs(abs(lane-2.68+bias)-.79));
			pool=clamp(tyre*(.07+.29*stain+.34*(1.-coarse))+.13*grit.g,0.,.7);
			// Mix off-axis asphalt to break rows of identical cracks.
			vec2 rotated=mat2(vec2(.8,-.6),vec2(.6,.8))*g;
			base=mix(base,texture(street,rotated).rgb,.27+.49*stain);
			base=mix(base,grit,edge*.87)*(1.-pool*.24);
			n=mix(n,texture(gravel_n,g).rg,.27*stain+edge*.63);
			base=mix(base,vec3(.59,.54,.4),band*(.32+ar.g*.51));
			snow*=clamp(.01+edge*(.19+.69*stain)+.38*(1.-tyre)*smoothstep(.035,.28,grit.g)*stain,0.,1.);
		}else{
			float ties=step(.62,fract(UV.y/.625))*step(abs(UV.x-2.5),1.23);
			base=mix(texture(gravel,g).rgb*.57,base*vec3(.62,.4,.23),ties);
			snow*=.22;
		}
	}else if(code==3. || code==6.){
		vec2 m=pos.xz/1.3;
		vec3 earth=texture(mud,m).rgb;
		vec3 scatter=texture(gravel,g).rgb;
		vec3 dry=texture(gravel_arm,g).rgb;
		float offset=UV.x-COLOR.b*8.;
		float rut=offset+.17*sin(.19*UV.y)+.26*sin(.066*UV.y)+.083*(dry.r-.7)+.21*earth.g;
		float track=code==3.?1.-smoothstep(.086,.39,abs(abs(rut)-.84)):0.;
		float sand=clamp(.18+stain*.44+(1.-dry.r)*.35+track*.38,0.,1.);
		pool=clamp(sand*(.25+track*.62+earth.g),.04,.89);
		base=mix(scatter*.89,earth,sand)*(1.-.27*pool);
		ar=mix(dry,texture(mud_arm,m).rgb,sand);
		n=mix(texture(gravel_n,g).rg,texture(mud_n,m).rg,sand);
		float depth=stain*.44+.61*dry.r+.48*scatter.g-.49*track-.23*sand;
		snow*=smoothstep(.38,.96,depth)*(code==6.?.82:.71);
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
	ALBEDO=mix(base,snow_color,snow)*(1.-wet*(.21+.25*pool));
	NORMAL_MAP=vec3(n,1.);
	NORMAL_MAP_DEPTH=1.-smoothstep(70.,173.,length(VERTEX));
	AO=ar.r;
	ROUGHNESS=mix(mix(clamp(ar.g,.66,.94),.36,metal),.93,snow)*(1.-wet*(.37+pool*.39));
	METALLIC=metal;
}
