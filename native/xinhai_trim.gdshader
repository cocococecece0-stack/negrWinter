shader_type spatial;
// UV.x is a per-face finish ID. No alpha sorting, screen copy or extra lights.
uniform sampler2D plaster : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D metal : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D timber_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D inlay : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brick : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D brick_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D brick_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D formwork : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rooms : repeat_disable, filter_linear_mipmap_anisotropic;
varying vec2 window_uv;
uniform bool night = false;
uniform float rain = 0.;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
varying vec3 world_pos;
varying flat float finish;
varying flat vec3 base;
varying vec2 uv_m;
void vertex(){
	world_pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(12000.,0.,0.);
	finish = UV.x;
	window_uv = vec2(mod(UV.y,2.),step(2.,UV.y));
	base = COLOR.rgb*COLOR.rgb;
	vec3 axis = abs(NORMAL.y)>.92 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(axis,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	vec3 p = VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	uv_m = vec2(dot(p,TANGENT),dot(p,BINORMAL));
}
void fragment(){
	vec3 albedo = base;
	vec3 glow = vec3(0.);
	float detail = 1.-smoothstep(16.,48.,length(VERTEX));
	float rough = .77;
	float metallic = 0.;
	vec2 arm = vec2(1.,rough);
	vec3 n = vec3(.5,.5,1.);
	if(finish==2. || finish>=11.){
		vec3 reflected = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		vec3 sky = mix(horizon,zenith,smoothstep(.0,.74,reflected.y));
		float bay = fract(dot(floor(world_pos.xz*.4),vec2(.279,.638))+floor(world_pos.y/3.15)*.831);
		float f = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
		float edge = .052+.82*f*f*f*f;
		rough = .175+.091*bay;
		arm.g = rough;
		albedo *= .58+.19*bay;
		glow = sky*edge*smoothstep(-.42,.26,reflected.y);
		if(finish>=11. && detail>0.) {
			// Intersect the view ray with a recess behind the glass. The
			// returns darken at the sides instead of wrapping the next room.
			float id = finish-11.;
			vec2 room = vec2(mod(id,4.),floor(id*.25));
			vec2 slant = vec2(-dot(VIEW,TANGENT),dot(VIEW,BINORMAL))/max(.23,dot(VIEW,NORMAL));
			vec2 back = window_uv + slant*vec2(.23,.32);
			vec2 inset = min(back,1.-back);
			float wall = smoothstep(-.024,.012,min(inset.x,inset.y));
			vec2 plate = (room+clamp(back,.023,.977))*.25;
			float light = texture(rooms,plate).r;
			float shade = (.09+.91*wall)*(.29+.71*smoothstep(.02,.22,window_uv.y));
			float active_room = max(step(id,1.),step(.44,fract(id*.613)));
			vec3 tint = mix(vec3(.61,.78,.9),vec3(1.,.52,.21),active_room);
			float energy = night ? mix(.035,1.12,active_room) : .23;
			// The opposite quay occludes the sky. Match the visible towers
			// at the same 26 m centres and break up reflections by pier.
			float along = (25.+abs(world_pos.z))/max(.09,abs(reflected.z));
			float hit = world_pos.x+reflected.x*along;
			float h = world_pos.y+reflected.y*along;
			float pier = abs(abs(mod(hit+50.,100.)-50.)-26.);
			float opposite = (1.-smoothstep(12.,14.,pier))*step(world_pos.z*reflected.z,0.)*(1.-smoothstep(35.,56.,h));
			float bars = smoothstep(.1,.3,fract(h/3.15))*smoothstep(.04,.17,fract(hit/2.15));
			vec3 reflection = mix(sky,vec3(.028,.044,.046)+.19*sky*bars,opposite);
			reflection = mix(vec3(.017,.061,.068),reflection,smoothstep(-4.,.5,h));
			albedo *= mix(1.,.43,detail);
			vec3 close_glass = reflection*(.14+.83*edge)+tint*light*shade*energy*(1.-edge);
			if(night && bay>.63) glow += vec3(.41,.19,.068)*(1.-edge)*.55;
			glow = mix(glow,close_glass,detail);
			rough = mix(rough,.126+.048*id/16.,detail);
			arm.g = rough;
		} else if (night && bay>.63) glow += vec3(.41,.19,.068)*(1.-edge)*.55;
	} else if(finish==3.){
		glow = base*(night ? 2.24 : 1.16);
		rough = .27;
	} else if(finish==1.){
		rough = .39;
		metallic = .48;
		if(detail>0.){
			vec2 st = uv_m*.4;
			albedo *= mix(1.,.72+1.6*texture(metal,st).g,detail);
			n = texture(metal_n,st).rgb;
			arm = texture(metal_arm,st).rg;
		}
	} else if(finish==7.){
		vec2 st = uv_m*.5;
		vec3 wood = texture(timber,st).rgb;
		// Retain lacquer and hull colours in the far index buffer.
		albedo = mix(base,wood*mix(vec3(.77),base*3.,.41),detail*.86);
		rough = .54;
		if(detail>0.) {
			n = texture(timber_n,st).rgb;
			arm = texture(timber_arm,st).rg;
		}
	} else if(finish==8.){
		vec2 st = uv_m*.34;
		float chased = texture(inlay,st).r;
		float raised = smoothstep(.29,.73,chased);
		albedo = mix(base*.64,vec3(.66,.356,.104),raised);
		metallic = .12+.62*raised;
		rough = .61-.27*raised;
		arm.g = rough;
		if (detail>0.) {
			vec2 d = vec2(.00098,0.);
			vec2 bevel = chased - vec2(texture(inlay,st+d.xy).r,texture(inlay,st+d.yx).r);
			n.xy += .42*bevel;
			arm.r = .76+.24*chased;
		}
	} else if(finish==9.){
		vec2 st = uv_m/3.;
		albedo *= texture(brick,st).rgb*1.82;
		if(detail>0.){
			n = texture(brick_n,st).rgb;
			arm = texture(brick_arm,st).rg;
		}
	} else if(finish==10.){
		vec2 thread = uv_m*270.;
		float visible = 1.-smoothstep(.14,.55,length(fwidth(thread)));
		albedo *= .91+.17*texture(plaster,uv_m*2.).r+visible*.08*sin(thread.x*6.28)*cos(thread.y*6.28);
		rough = .96;
		arm.y = rough;
	} else if(detail>0.){
		albedo *= mix(1.,.46+1.27*texture(plaster,uv_m).r,detail);
		n = texture(plaster_n,uv_m).rgb;
		arm = texture(plaster_arm,uv_m).rg;
		if(finish==5.) rough = .54;
	}
	// Tide staining only at ground level. Metal, timber and stone keep
	// different gloss at grazing angles, even during the storm.
	if(world_pos.y<.72 && finish!=3.){
		float grime = 1.-smoothstep(.0,.63,world_pos.y+.17*(arm.r-.7));
		albedo *= mix(vec3(1.),vec3(.61,.69,.64),grime*detail);
	}
	bool lock = abs(world_pos.x)<50. && abs(world_pos.z)<50.;
	if(lock && detail>0. && finish==0.){
		// Tie cones, seams and chipped form edges on four metres of cast
		// stone. The photographic plaster supplies the smaller grain.
		vec2 fuv = uv_m*.25;
		float h = texture(formwork,fuv).r;
		vec2 step_uv = vec2(1./float(textureSize(formwork,0).x),0.);
		n.xy += vec2(h-texture(formwork,fuv+step_uv.xy).r,h-texture(formwork,fuv+step_uv.yx).r)*.78;
		float seam = 1.-smoothstep(.19,.59,h);
		arm.r *= 1.-.56*seam;
		arm.g = clamp(.79*arm.g+.18+.24*seam,.26,.99);
		albedo *= mix(1.,.38+.93*h,detail);
	}
	if(lock && detail>0. && (finish==0. || finish==1. || finish==7. || finish==9.)){
		// Runoff is correlated with the scanned mortar and roughness, with
		// separate weathering scales for dragged rain and individual chips.
		float streak = texture(plaster_arm,uv_m*vec2(.77,.063)).g;
		float cavity = 1.-arm.r;
		float dirt = clamp(1.6*cavity+.49*smoothstep(.45,.84,streak),0.,1.);
		albedo *= mix(vec3(1.),vec3(.55,.51,.43),dirt*detail);
		rough = mix(rough,.91,dirt*.47);
		if(finish==1.){
			float worn = smoothstep(.54,.91,arm.g)*detail;
			albedo = mix(albedo,vec3(.195,.092,.037),worn*.26);
			metallic = .69-.36*worn;
		}
	}
	if(rain>0. && world_pos.y>.1 && finish!=3. && (abs(world_pos.z)<22. || (lock && world_pos.y>5.9))){
		float coat = rain*detail*(.27+.52*max((mat3(INV_VIEW_MATRIX)*NORMAL).y,0.));
		albedo *= 1.-.24*coat;
		rough = mix(rough,.22,coat);
		arm.g = mix(arm.g,.24,coat);
	}
	ALBEDO = albedo;
	EMISSION = glow;
	METALLIC = metallic;
	AO = mix(1.,arm.r,detail);
	ROUGHNESS = mix(rough,clamp(arm.g,.2,.94),detail*.6);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = detail*(lock && finish==9. ? .89 : .51);
}
