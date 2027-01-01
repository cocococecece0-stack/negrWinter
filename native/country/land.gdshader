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
varying vec3 fold;
void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz+shift;
	slope = NORMAL;
	// Project the cliff material into the tangent plane of each outcrop.
	vec3 axis=abs(NORMAL.x)>.83 ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
	BINORMAL=normalize(cross(axis,NORMAL));
	TANGENT=normalize(cross(NORMAL,BINORMAL));
	// Bedrock follows a continuous fold through x, z and elevation.
	// Its wavelength is much longer than the 5 m detail grid. Use the
	// same function at shared vertices, with no cell-local phase.
	fold=sin(mat3(vec3(.031,-.017,.013),vec3(.019,.026,.034),vec3(.012,.029,-.018))*pos);
	deflect = vec2(COLOR.g-COLOR.b,COLOR.r-COLOR.a)*4.3;
}
#include "paths.gdshaderinc"
void fragment(){
	// Deposited snow, drainage, tree cover & concavity are baked at 10 m.
	// The two large scans have independent world orientations and offsets.
	vec3 normal=normalize(slope);
	vec2 q=pos.xz;
	vec2 moss=(mat2(vec2(.8,.6),vec2(-.6,.8))*q+deflect*.55)/15.;
	// A single oblique projection collapsed on slopes parallel to
	// its projection vector. Each vertical face now keeps metric scale.
	vec2 slab=(q+deflect*.42+fold.xy*6.4)/50.;
	vec2 wall_x=(vec2(pos.z,-pos.y)+deflect*.38+fold.yz*6.4)/50.;
	vec2 wall_z=(vec2(pos.x,-pos.y)-deflect*.38+fold.xz*6.4)/50.;
	vec3 weights=normal*normal;
	weights*=weights;
	weights/=dot(weights,vec3(1.));
	vec2 drift=(mat2(vec2(.6,-.8),vec2(.8,.6))*q+deflect*2.1)/80.;
	vec3 grass=texture(heath,moss).rgb;
	vec3 bank=texture(talus,slab).rgb;
	if(weights.y<.992){
		bank=bank*weights.y+texture(talus,wall_x).rgb*weights.x+texture(talus,wall_z).rgb*weights.z;
	}
	// Cross a second exposure of the same outcrop at a different bedding
	// angle. Weight by the joint face, avoiding a hard axis split.
	if(weights.y<.88){
		mat2 bedding=mat2(vec2(.741,-.143),vec2(.143,.741));
		vec3 ledge=texture(talus,bedding*wall_x+.31).rgb*weights.x;
		ledge+=texture(talus,bedding*wall_z-.12).rgb*weights.z;
		float seam=smoothstep(-.85,.94,fold.z+.73*fold.x+.51*COLOR.g-.31);
		bank=mix(bank,ledge+weights.y*bank,seam*.74);
		bank*=mix(vec3(.73,.78,.84),vec3(1.23,1.11,.97),seam);
	}
	vec3 snow=texture(powder,drift+fold.yz*.085).rgb;
	float slope_rock=1.-smoothstep(.52,.947,normal.y);
	float beach=1.-smoothstep(-32.55,-28.6,pos.y);
	float east=smoothstep(4350.,5740.,pos.x);
	float bed=smoothstep(.06,.48,bank.r+COLOR.a*.51+beach*.19+.29*east-.14*COLOR.b);
	float rock=max(slope_rock,bed*.85);
	float root_zone=UV.x*(1.-smoothstep(84.,156.,length(VERTEX)));
	float cavity=clamp(COLOR.a*.64+COLOR.b*.46+.29*root_zone,0.,1.);
	float silt=smoothstep(.46,.86,COLOR.g+beach*.27+.085*COLOR.b-grass.g*.6)*(1.-slope_rock);
	// Worn margins follow the real walking graph, not the road centre.
	float wear=0.;
	if(length(VERTEX)<225.){
		float distance_to_path=worn(q)+.28*deflect.x+grass.g*.55-.2;
		wear=(1.-smoothstep(.47,1.64,distance_to_path))*(1.-smoothstep(133.,225.,length(VERTEX)));
		silt=max(silt,wear*.93);
	}
	float cold=COLOR.r+.13*(wetness-.28);
	float pack=smoothstep(.31,1.04,cold+snow.r*.61+.11*fold.x+.082*fold.y+.125*normal.x-.35*rock-.23*COLOR.b-.21*COLOR.a);
	pack*=(1.-root_zone*.48)*smoothstep(.43,.95,normal.y)*(1.-wear*.87);
	vec3 mossy=grass*vec3(.63,.81,.61);
	vec3 rock_tint=mix(vec3(.85,.92,1.01),vec3(.57,.64,.75),east);
	vec3 base=mix(mossy,bank*rock_tint,rock);
	vec3 ice=mix(snow*.85,vec3(.63,.68,.73),.29);
	// Salt spray and vegetation interrupt the snow on the sheltered bank.
	float bay=1.-smoothstep(220.,430.,length(q-vec2(-1920.,6588.)));
	float spray=1.-smoothstep(-32.4,-25.2,pos.y+fold.y*.78);
	pack*=1.-bay*clamp(.36+.51*spray+.22*COLOR.b-.14*fold.z,0.,.98);
	base=mix(base,bank*vec3(.51,.58,.62),bay*spray*(.54+.24*fold.x));
	// Cross fade microrelief before the low-cost, three-scan far tier.
	float near_weight=1.-smoothstep(44.,128.,length(VERTEX));
	vec3 arm=vec3(.98,.82,0.);
	vec2 bump=vec2(.5);
	if(near_weight>.001){
		vec2 n1=texture(heath_n,moss).rg-.5;
		n1=vec2(.8*n1.x+.6*n1.y,-.6*n1.x+.8*n1.y)+.5;
		vec2 crag=texture(talus_n,slab).rg-.5;
		vec3 ore=texture(talus_arm,slab).rgb;
		if(weights.y<.992){
			vec2 side=texture(talus_n,wall_x).rg-.5;
			vec2 front=texture(talus_n,wall_z).rg-.5;
			vec3 gradient=vec3(crag.x,0.,crag.y)*weights.y+vec3(0.,-side.y,side.x)*weights.x+vec3(front.x,-front.y,0.)*weights.z;
			vec3 vgradient=mat3(VIEW_MATRIX)*gradient;
			crag=vec2(dot(TANGENT,vgradient),dot(BINORMAL,vgradient));
			ore=ore*weights.y+texture(talus_arm,wall_x).rgb*weights.x+texture(talus_arm,wall_z).rgb*weights.z;
		}
		bump=mix(n1,crag+.5,rock);
		arm=mix(texture(heath_arm,moss).rgb,ore,rock);
		float seam=clamp(rock*(.29+.42*slope_rock)+.10*east,0.,.84);
		if(seam>.025){
			vec2 plane=weights.y>=max(weights.x,weights.z)?q:(weights.x>weights.z?pos.zy:pos.xy);
			vec2 uv=(plane+deflect*.082)/2.;
			vec3 basalt_scan=texture(basalt,uv).rgb;
			base=mix(base,basalt_scan*vec3(1.23,1.32,1.48)+.17*bank,seam*near_weight);
			vec2 fine=texture(basalt_n,uv).rg-.5;
			vec3 grad=weights.y>=max(weights.x,weights.z)?vec3(fine.x,0.,fine.y):(weights.x>weights.z?vec3(0.,fine.y,fine.x):vec3(fine,0.));
			vec3 view_fine=mat3(VIEW_MATRIX)*grad;
			bump=mix(bump,.5+vec2(dot(view_fine,TANGENT),dot(view_fine,BINORMAL)),seam);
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
			vec2 powder_xy=texture(powder_n,drift+fold.yz*.085).rg-.5;
			vec2 grain=texture(grain_n,q*.5).xy-.5;
			bump=mix(bump,vec2(.5)+vec2(dot(vec2(.6,-.8),powder_xy),dot(vec2(.8,.6),powder_xy))+.75*grain,pack);
			arm=mix(arm,texture(powder_arm,drift+fold.yz*.085).rgb,pack);
		}
	}
	base=mix(base,ice,pack);
	float wet=clamp(max(1.-smoothstep(-32.61,-31.82,pos.y),wetness*.64+.35*silt),0.,1.)*(1.-.87*pack);
	ALBEDO=base*(1.-.32*wet)*(1.-.33*cavity);
	AO=mix(1.,arm.r,near_weight)*(1.-COLOR.a*.42)*(1.-.33*root_zone);
	ROUGHNESS=mix(clamp(arm.g,.70,.91),clamp(arm.g,.86,.97),pack)*(1.-.43*wet);
	METALLIC=0.;
	NORMAL_MAP=vec3(bump,1.);
	NORMAL_MAP_DEPTH=near_weight*1.17;
}
