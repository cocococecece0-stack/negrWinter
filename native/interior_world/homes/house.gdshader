shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Metres in the leased room. Four shared sets, local circuit state.
// Passive shell and all fitted furniture use the same opaque submission.
uniform sampler2D timber_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fabric : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D thread : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float power = 1.;
uniform float reading = 1.;
uniform float work = 0.;
uniform float daylight = 1.;
uniform int region = 0;
uniform vec4 place=vec4(0.);
uniform float top=-1.;
uniform bool bakery=false;
uniform int seals = -1; // -1 outside the leased attic
uniform vec2 settle = vec2(1.474, 3.72);
uniform vec2 tea = vec2(0.704, 2.063);
uniform bool workshop = false;
varying vec3 room;
varying vec2 metres;
varying flat float kind;

void vertex() {
	room=VERTEX;
	kind=UV.x;
	vec3 axis=abs(NORMAL.y)>.93 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT=normalize(cross(axis,NORMAL));
	BINORMAL=cross(NORMAL,TANGENT);
	metres=vec2(dot(room,TANGENT),dot(room,BINORMAL));
}
float joint(vec2 cell,vec2 width){
	vec2 edge=abs(fract(cell+.5)-.5);
	vec2 feather=max(fwidth(cell),vec2(.0001));
	vec2 line=(1.-smoothstep(vec2(0.),width+feather,edge))*width/(width+.45*feather);
	return max(line.x,line.y);
}
float contact(vec2 center,vec2 half_size,float soft){
	vec2 away=max(abs(room.xz-center)-half_size,vec2(0.));
	return 1.-smoothstep(0.,soft,length(away));
}
void fragment() {
	vec3 dye=COLOR.rgb*COLOR.rgb;
	vec3 bump=vec3(.5,.5,1.);
	vec3 glow=vec3(0.);
	float ao=1.;
	float metal=0.;
	float rough=.71;
	float strength=1.;
	if(kind==7. || kind==8.) {
		vec2 st=metres*.5;
		float gap=0.;
		if (kind==8.) {
			vec2 boards=metres*vec2(.63,5.35);
			boards.x+=fract(floor(boards.y)*.611);
			float shift=fract(dot(floor(boards),vec2(.378,.694)));
			st+=vec2(shift,fract(shift*5.));
			gap=joint(boards,vec2(.002,.012));
			dye*=.84+.23*shift;
		}
		vec3 ar=texture(timber_arm,st).rgb;
		vec3 oak=texture(timber_diffuse,st).rgb;
		if(kind==8.){
			// Keep the measured grain and plank joints. Applying a second
			// saturated red stain to the scan clipped the sunlit boards.
			float value=dot(oak,vec3(.29,.58,.13));
			oak=mix(vec3(value),oak,.34);
			dye*=clamp(.46+oak*(OUTPUT_IS_SRGB?1.28:2.65),vec3(.38),vec3(1.35));
		}else{
			dye*=clamp(vec3(.39)+oak*3.8,vec3(.28),vec3(1.75));
		}
		dye*=1.-gap*.72;
		ao=ar.r*(1.-gap*.56);
		rough=clamp(ar.g*.77+.13+gap*.28,.36,.86);
		bump=texture(timber_nor_gl,st).rgb;
	} else if (kind==10. || kind==12.) {
		vec2 st=metres/.63;
		vec3 ar=texture(weave,st).rgb;
		dye*=.65+1.3*texture(fabric,st).b;
		bump=texture(thread,st).rgb;
		ao=ar.r;
		rough=clamp(ar.g,.75,.96);
		if (kind==12.) glow=dye*reading*.96;
	} else if (kind==9. || kind==11.) {
		vec2 st=metres/1.5;
		float gap=kind==9. ? joint(metres*1.667,vec2(.008)) : 0.;
		vec3 ar=texture(stone_arm,st).rgb;
		dye*=(.43+.9*texture(stone_diffuse,st).rgb)*(1.-.71*gap);
		bump=texture(stone_nor_gl,st).rgb;
		rough=clamp(.12+ar.g*.71+.37*gap,.20,.93);
		ao=ar.r*(1.-.4*gap);
	} else if(kind==1. || kind==2. || kind==6. || kind==13.) {
		metal=kind==1. ? .89 : (kind==6. ? .47 : .0);
		rough=(kind==2. || kind==13.) ? .164 : .276;
		rough+=.13*texture(grain,metres).g;
		bump=texture(relief,metres*.7).rgb;
		strength=.09;
	} else if(kind>=16. && kind<22.) {
		float occupied=step(kind-15.,float(seals));
		dye=mix(vec3(.063,.042,.021),vec3(.48,.069,.031),occupied);
		rough=mix(.60,.31,occupied);
		glow=occupied*work*vec3(.21,.046,.011);
	} else if(kind==3. || kind==14. || kind==15.) {
		glow=dye*(kind==14. ? work : (kind==15. ? reading : power))*1.36;
		rough=.32;
	} else {
		vec2 st=metres/(region==3 ? 2.0 : 1.85);
		vec3 ar=texture(grain,st).rgb;
		bump=texture(relief,st).rgb;
		float detail=kind==0. ? .96 : .32;
		dye*=mix(vec3(1.),.40+1.24*texture(wall,st).rgb,detail);
		ao=mix(1.,ar.r,detail);
		rough=clamp(ar.g,.62,.93);
		strength=detail;
	}
	// Only on the actual horizontal receiver. No floor decals, extra
	// transparency or baked silhouette left behind by a moving item.
	if(kind==7. && abs(room.y-top)<.0006 && place.z>0.){
		vec2 q=(room.xz-place.xy)/place.zw;
		float touch=1.-smoothstep(.48,1.94,dot(q,q));
		if(region==2){
			vec2 cup=vec2(abs(room.x-.695)-.155,room.z-.221);
			touch=max(touch,1.-smoothstep(.00095,.00395,dot(cup,cup)));
		}
		dye*=1.-.39*touch;
		ao*=1.-.52*touch;
	}
	if(bakery && kind==7. && abs(room.y-.9695)<.0006){
		vec2 q=vec2(mod(room.x-1.106+.38,.76)-.38,room.z+2.347);
		dye*=.56+.44*smoothstep(.0018,.0053,dot(q,q));
	}
	// Contact on the actual 10 x 8 m floor, including the shower threshold.
	// No kitchen shadow in the vehicle bay or in the merchant galleries.
	vec2 edge=vec2(5.,4.)-abs(room.xz-vec2(2.5,3.35));
	float wall_distance=min(edge.x,edge.y);
	if(room.y>=-.005 && room.y<.035 && (kind==8. || kind==9. || kind==10.)) {
		float support=max(contact(vec2(-1.32,6.012),vec2(.812,.989),.26),
			contact(settle,vec2(.93,.325),.32));
		if (region==2) support=max(support,.92*contact(tea,vec2(.295,.29),.21));
		support=max(support,.55*contact(vec2(0.),vec2(.93,.29),.3));
		if (region==3 && seals>=0) support=max(support,contact(vec2(7.15,4.29),vec2(.30,.59),.30));
		if (!workshop && region!=3) support=max(support,contact(vec2(6.17,3.02),vec2(.89,.281),.23));
		float shade=(1.-.50*support)*(.56+.44*smoothstep(.0,.34,wall_distance));
		ao*=shade;
		dye*=shade;
	}
	if (room.y>.03 && wall_distance<.05) {
		ao*=.62+.38*smoothstep(.0,.40,room.y);
		if(region!=3) ao*=.68+.32*smoothstep(.0,.40,3.3-room.y);
	}
	// Diffuse winter sky at the window and warm bounce at the working surface.
	float sky=(1.-smoothstep(-.6,2.83,room.z))*(1.-smoothstep(1.34,2.65,abs(room.x-.68)));
	vec3 fill=(region==3 ? vec3(.026,.035,.060) : vec3(.078,.107,.14))*daylight*sky;
	if(region==2) {
		float caustic=sin(room.z*3.4+TIME*.62)*cos(room.x*4.2-TIME*.38);
		fill+=sky*vec3(.014,.056,.069)*(.64+.36*caustic);
	}
	// Indirect colour only, in the same pass as the opaque room.
	// A smooth falloff around the actual wall bracket and archive hearth
	// avoids leaking a new shadowless bulb into the street.
	vec3 bed=room-vec3(-2.19,1.73,6.031);
	float spill=max(0.,1.-dot(bed,bed)*.26);
	fill+=power*vec3(.35,.156,.064)*spill*spill;
	if(region==3 && seals>=0) {
		vec3 fire=(room-vec3(6.97,.41,4.29))*vec3(.45,.61,.62);
		float pool=max(0.,1.-dot(fire,fire));
		fill+=vec3(.49,.137,.031)*pool*pool;
	}
	EMISSION=glow+dye*fill*ao;
	ALBEDO=dye;
	ROUGHNESS=rough;
	METALLIC=metal;
	AO=ao;
	AO_LIGHT_AFFECT=.45;
	NORMAL_MAP=bump;
	NORMAL_MAP_DEPTH=strength*(1.-smoothstep(6.,13.,length(VERTEX)));
}
