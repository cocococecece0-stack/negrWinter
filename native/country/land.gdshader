shader_type spatial;
render_mode cull_disabled;
uniform sampler2D heath : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D heath_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D heath_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D talus : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D talus_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D talus_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D basalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D basalt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D basalt_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marsh : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marsh_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marsh_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D powder : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D powder_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D powder_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wetness;
uniform vec3 shift;
varying vec3 pos;
varying vec3 slope;
uniform sampler2D grain_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec2 deflect;
void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz+shift;
	slope = NORMAL;
	// Project the cliff material into the tangent plane of each outcrop.
	vec3 axis=abs(NORMAL.x)>.83 ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
	BINORMAL=normalize(cross(axis,NORMAL));
	TANGENT=normalize(cross(NORMAL,BINORMAL));
	deflect = vec2(COLOR.g-COLOR.b,COLOR.r-COLOR.a)*4.3;
}
void fragment(){
	// Deposited snow, drainage, tree cover & concavity are baked at 10 m.
	// The two large scans have independent world orientations and offsets.
	vec3 normal=normalize(slope);
	vec2 q=pos.xz;
	vec2 moss=(mat2(vec2(.8,.6),vec2(-.6,.8))*q+deflect*.55)/15.;
	vec2 slab=(q+vec2(.45,-.64)*pos.y+deflect)/50.;
	vec2 drift=(mat2(vec2(.6,-.8),vec2(.8,.6))*q+deflect*2.1)/80.;
	vec3 grass=texture(heath,moss).rgb;
	vec3 bank=texture(talus,slab).rgb;
	vec3 snow=texture(powder,drift).rgb;
	float slope_rock=1.-smoothstep(.52,.947,normal.y);
	float beach=1.-smoothstep(-32.55,-28.6,pos.y);
	float east=smoothstep(4350.,5740.,pos.x);
	float bed=smoothstep(.06,.48,bank.r+COLOR.a*.51+beach*.19+.29*east-.14*COLOR.b);
	float rock=max(slope_rock,bed*.85);
	float cavity=clamp(COLOR.a*.64+COLOR.b*.46,0.,1.);
	float silt=smoothstep(.46,.86,COLOR.g+beach*.27+.085*COLOR.b-grass.g*.6)*(1.-slope_rock);
	float cold=COLOR.r+.13*(wetness-.28);
	float pack=smoothstep(.31,1.04,cold+snow.r*.61-.35*rock-.23*COLOR.b-.21*COLOR.a);
	pack*=smoothstep(.43,.95,normal.y);
	vec3 mossy=grass*vec3(.63,.81,.61);
	vec3 rock_tint=mix(vec3(.85,.92,1.01),vec3(.57,.64,.75),east);
	vec3 base=mix(mossy,bank*rock_tint,rock);
	vec3 ice=mix(snow*.85,vec3(.63,.68,.73),.29);
	// Cross fade microrelief before the low-cost, three-scan far tier.
	float near_weight=1.-smoothstep(44.,128.,length(VERTEX));
	vec3 arm=vec3(.98,.82,0.);
	vec2 bump=vec2(.5);
	if(near_weight>.001){
		vec2 n1=texture(heath_n,moss).rg-.5;
		n1=vec2(.8*n1.x+.6*n1.y,-.6*n1.x+.8*n1.y)+.5;
		bump=mix(n1,texture(talus_n,slab).rg,rock);
		arm=mix(texture(heath_arm,moss).rgb,texture(talus_arm,slab).rgb,rock);
		float seam=clamp(rock*(.39+.58*slope_rock)+.16*east,0.,1.);
		if(seam>.025){
			vec2 plane=(abs(normal.x)>.62?pos.zy:(abs(normal.z)>.62?pos.xy:q));
			vec2 uv=(plane+deflect*.12)/2.;
			vec3 basalt_scan=texture(basalt,uv).rgb;
			base=mix(base,basalt_scan*vec3(1.23,1.32,1.48)+.17*bank,seam*near_weight);
			bump=mix(bump,texture(basalt_n,uv).rg,seam);
			arm=mix(arm,texture(basalt_arm,uv).rgb,seam);
		}
		if(silt>.01 || (pack<.96 && COLOR.b>.26)){
			vec2 t=mat2(vec2(.96,.28),vec2(-.28,.96))*q/1.3;
			float mud=max(silt,clamp(COLOR.b*.54,0.,.48)*(1.-rock));
			base=mix(base,texture(marsh,t).rgb*1.24,mud*near_weight);
			bump=mix(bump,texture(marsh_n,t).rg,mud);
			arm=mix(arm,texture(marsh_arm,t).rgb,mud);
		}
		if(pack>.01){
			vec2 powder_xy=texture(powder_n,drift).rg-.5;
			vec2 grain=texture(grain_n,q*.5).xy-.5;
			bump=mix(bump,vec2(.5)+vec2(dot(vec2(.6,-.8),powder_xy),dot(vec2(.8,.6),powder_xy))+.75*grain,pack);
			arm=mix(arm,texture(powder_arm,drift).rgb,pack);
		}
	}
	base=mix(base,ice,pack);
	float wet=clamp(max(1.-smoothstep(-32.61,-31.82,pos.y),wetness*.64+.35*silt),0.,1.)*(1.-.87*pack);
	ALBEDO=base*(1.-.32*wet)*(1.-.33*cavity);
	AO=mix(1.,arm.r,near_weight)*(1.-COLOR.a*.42);
	ROUGHNESS=mix(clamp(arm.g,.70,.91),clamp(arm.g,.86,.97),pack)*(1.-.43*wet);
	METALLIC=0.;
	NORMAL_MAP=vec3(bump,1.);
	NORMAL_MAP_DEPTH=near_weight*1.17;
}
