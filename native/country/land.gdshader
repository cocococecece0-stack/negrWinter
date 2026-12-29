shader_type spatial;
render_mode cull_disabled;
uniform sampler2D turf : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D turf_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D turf_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D street : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D street_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D street_arm : filter_linear_mipmap_anisotropic, repeat_enable;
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
	vec2 tex=UV/3.;
	vec3 ar,base;
	vec2 n;
	float pack=COLOR.g;
	float metal=0.;
	if(code==0.){
		vec2 grass=pos.xz*.5;
		vec2 dirt=vec2(-pos.z,pos.x)/3.15;
		float macro=texture(litter,pos.xz/78.).g;
		float dry=smoothstep(.035,.18,macro);
		base=mix(texture(turf,grass).rgb,texture(litter,dirt).rgb,dry);
		vec2 xy=texture(litter_n,dirt).rg;
		n=mix(texture(turf_n,grass).rg,vec2(xy.y,1.-xy.x),dry);
		ar=mix(texture(turf_arm,grass).rgb,texture(litter_arm,dirt).rgb,dry);
		float rock=max(1.-smoothstep(.65,.96,slope.y),1.-smoothstep(-33.,-28.,pos.y+macro*4.));
		vec2 plane=(abs(slope.x)>.63?pos.zy:abs(slope.z)>.63?pos.xy:pos.xz)/2.7;
		base=mix(base,texture(cliff,plane).rgb,rock);
		n=mix(n,texture(cliff_n,plane).rg,rock);
		ar=mix(ar,texture(cliff_arm,plane).rgb,rock);
		pack=smoothstep(.36,.87,pack+macro*1.45)*smoothstep(.54,.97,slope.y);
		tex=pos.xz*.5;
	}else{
		base=texture(street,tex).rgb;
		n=texture(street_n,tex).rg;
		ar=texture(street_arm,tex).rgb;
		if(code==1.){
			float half_w=6.;
			float line=1.-smoothstep(.04,.10+fwidth(UV.x),abs(UV.x-half_w));
			float band=step(.45,fract(UV.y/7.))*line;
			base=mix(base,vec3(.76,.63,.38),band*.81);
			pack*=.16+.5*smoothstep(3.8,5.9,abs(UV.x-half_w));
		}else if(code==2.){
			float ties=step(.62,fract(UV.y/.625))*step(abs(UV.x-2.5),1.23);
			base=mix(base*1.55,base*vec3(.62,.4,.23),ties);
			pack*=.22;
		}else if(code==3.){
			base=texture(litter,UV/3.15).rgb;
			n=texture(litter_n,UV/3.15).rg;
			ar=texture(litter_arm,UV/3.15).rgb;
			pack*=.45;
		}else{
			metal=step(4.5,code)*.84;
			base*=mix(vec3(2.1,2.0,1.82),vec3(1.44,1.32,1.26),metal);
			pack*=max(slope.y,0.)*.32;
		}
	}
	if(pack>.01){
		base=mix(base,texture(snow,tex).rgb,pack);
		ar=mix(ar,texture(snow_arm,tex).rgb,pack);
		n=mix(n,texture(snow_n,tex).rg,pack);
	}
	float wet=max(wetness*(1.-pack),1.-smoothstep(-32.6,-31.8,pos.y));
	ALBEDO=base*(1.-.31*wet);
	NORMAL_MAP=vec3(n,1.);
	AO=ar.r;
	ROUGHNESS=mix(clamp(ar.g,.67,.94),.34,metal)*(1.-wet*.46);
	METALLIC=metal;
}
