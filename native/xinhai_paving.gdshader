shader_type spatial;
// Same scanned finishes as the street batch. Only the three materials in
// Xinhai, with stone kerbs, tactile paving and a rain response on the canal.
uniform sampler2D metal : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D cement : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cement_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cement_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D asphalt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D asphalt_r : repeat_enable, filter_linear_mipmap;
uniform float rain = 0.;
uniform bool night = false;
varying flat float kind;
varying flat float top;
varying vec3 world;
varying vec2 metres;
void vertex(){
	kind = round(INSTANCE_CUSTOM.r*4.);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(12000.,0.,0.);
	top = NORMAL.y;
	BINORMAL = abs(top)>.5 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = cross(BINORMAL,NORMAL);
	metres = vec2(dot(world,TANGENT),dot(world,BINORMAL));
}
void fragment(){
	float d = length(VERTEX);
	float close_up = 1.-smoothstep(30.,92.,d);
	vec3 color = COLOR.rgb;
	float rough = .84;
	float alloy = 0.;
	vec3 bump = vec3(.5,.5,1.);
	vec2 arm = vec2(1.,rough);
	vec3 glow = vec3(0.);
	if(kind==3.){
		vec2 st = metres*.4;
		color *= .68+1.7*dot(texture(metal,st).rgb,vec3(.21,.72,.07));
		if(d<92.) bump = texture(metal_n,st).rgb;
		arm = texture(metal_arm,st).rg;
		rough = .26+.55*arm.g;
		alloy = .28;
	} else if(kind==4.){
		// Physical seams and aggregate come from one 2 m paving scan.
		vec2 slab = metres*.5;
		vec3 stone = texture(cement,slab).rgb;
		color *= .32+3.45*stone;
		rough = .79;
		if(d<92.){
			bump = texture(cement_n,slab).rgb;
			arm = texture(cement_arm,slab).rg;
			rough = mix(rough,clamp(arm.g,.36,.96),close_up);
		}
		if(top>.5 && world.y<.03){
			vec2 block = abs(mod(world.xz+50.,100.)-50.);
			vec2 pixel = max(fwidth(metres),vec2(.009));
			color *= mix(1.,arm.r,close_up*.45);
			if(abs(world.z)<=10. && block.x<4.02){
				float gap = abs(block.x-2.93);
				float band = 1.-smoothstep(.012,.036+pixel.x,abs(gap-.19));
				color = mix(color,vec3(.04,.105,.117),1.-smoothstep(.17,.22,gap));
				color = mix(color,vec3(.47,.235,.065),band);
				alloy = .51*band;
				rough -= .24*band;
			} else {
				float route = abs(world.z)<50. ? abs(block.y-14.) : min(block.x,block.y);
				float lane = abs(route-1.85);
				float rim = 1.-smoothstep(.14,.19+pixel.x,lane);
				float ribs = .74+.21*cos(lane*71.)*(1.-smoothstep(.01,.13,pixel.x));
				color = mix(color,vec3(.58,.32,.11)*ribs,rim*close_up);
				if(abs(world.z)>50. && route<5.18){
					vec2 lane_uv = world.xz*.44;
					float pavement = 1.-smoothstep(4.92,5.15,route);
					float grit = texture(asphalt_r,lane_uv).r;
					vec3 tar = texture(asphalt,lane_uv).rgb;
					float track = (1.-smoothstep(.05,.86,abs(route-2.61)))*close_up;
					tar *= vec3(.78,.84,.87)*(1.-.19*track);
					tar = mix(tar,vec3(.88,.78,.52),1.-smoothstep(.047,.081+pixel.x,abs(route-4.51)));
					color = mix(color,tar,pavement);
					rough = mix(rough,.46+.37*grit-.12*track,pavement);
					if(d<92.) bump = mix(bump,texture(asphalt_n,lane_uv).rgb,pavement);
					arm = mix(arm,vec2(1.,grit),pavement);
				}
				color *= 1.-.33*(1.-smoothstep(0.,.95,abs(abs(world.z)-10.)))*step(4.,block.x);
			}
			if(abs(world.x)<50. && abs(world.z)>10. && abs(world.z)<50.){
				// A dark aggregate strip, expansion cuts and a recessed linear
				// drain between the promenade and the market frontage.
				float z = abs(world.z);
				float cut = abs(mod(world.x+1.075,2.15)-1.075);
				float border = 1.-smoothstep(.59,.64,abs(z-17.65));
				if(border>0.){
					vec2 st = world.xz*.44;
					float grain = texture(asphalt_r,st).r;
					color = mix(color,texture(asphalt,st).rgb*.83,border);
					bump = mix(bump,texture(asphalt_n,st).rgb,border*close_up);
					rough = mix(rough,.42+.4*grain,border);
				}
				float joint = (1.-smoothstep(.006,.018+pixel.x,cut))*close_up;
				float drain = 1.-smoothstep(.074,.092+pixel.y,abs(z-18.38));
				float slots = .52+.43*cos(world.x*86.)*(1.-smoothstep(.018,.069,pixel.x));
				color *= 1.-.36*joint;
				color = mix(color,vec3(.054,.063,.053)*slots,drain);
				alloy = max(alloy,drain*.62);
				arm.r *= 1.-.55*drain-.12*joint;
				if(world.z<0. && abs(z-20.3)<1.48){
					// Contact under the five cafe sets, including the shadow side.
					float seat = clamp(round((world.x+33.)/3.3),0.,2.)*3.3-33.;
					float dx = min(abs(world.x-seat),min(abs(world.x-18.),abs(world.x-32.)));
					float r = length(vec2(dx*.83,z-20.3));
					float contact_ao = 1.-smoothstep(.21,1.38,r);
					color *= 1.-.36*contact_ao;
					arm.r *= 1.-.54*contact_ao;
				}
				float recess = max(0.,25.-z);
				float facade = (1.-smoothstep(12.9,14.,abs(block.x-26.)))*(1.-smoothstep(25.,25.2,z));
				float contact = facade*(1.-smoothstep(0.,1.46,recess));
				color *= 1.-.37*contact;
				arm.r *= 1.-.54*contact;
				if(night || rain>0.){
					vec3 r = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
					float t = (24.6-z)/max(.05,r.z*sign(world.z));
					float hit = world.x+r.x*t;
					float y = r.y*t;
					float front = (1.-smoothstep(12.,13.,abs(abs(hit)-26.)))*step(z,24.6);
					float gap = abs(mod(hit-26.*sign(hit),4.3)-2.15);
					float sign_light = (1.-smoothstep(1.29,1.77,gap))/(1.+4.*abs(y-2.94));
					glow += vec3(1.,.48,.18)*(.22*contact+.47*rain*front*sign_light)*(night ? 1. : .46);
				}
			}
			if(rain>0.){
				// Water collects in the joints before it films the crowns.
				float wet = clamp(.25+2.7*(1.-arm.r)+.26*(1.-arm.g),0.,1.)*rain*close_up;
				float basin = textureLod(asphalt_r,world.xz*.038,3.).r;
				float film = wet*smoothstep(.43,.72,basin+.18*(1.-arm.g));
				rough = mix(rough,.24-.14*film,wet);
				float grazing = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
				glow += vec3(.11,.15,.18)*film*grazing*grazing;
				if(abs(world.z)<21.){
					vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
					vec2 spot = world.xz+ray.xz*(4.16/max(.11,ray.y));
					vec2 light = abs(mod(spot+50.,100.)-50.)-vec2(17.,10.2);
					glow += vec3(.91,.42,.16)*film/(1.+dot(light,light));
				}
				color *= 1.-wet*.38;
				bump.xy = mix(bump.xy,vec2(.5),wet*.58);
			}
			if(night && abs(world.z)<25.){
				vec2 delta = vec2(mod(block.x-4.5,11.)-5.5,abs(world.z)-9.71);
				glow += vec3(.21,.078,.016)*close_up/(1.+.53*dot(delta,delta));
			}
		}
	}
	ALBEDO = color;
	AO = mix(1.,arm.r,close_up);
	METALLIC = alloy;
	EMISSION = glow;
	ROUGHNESS = rough;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = (kind==4. ? .78 : .48)*close_up;
}
