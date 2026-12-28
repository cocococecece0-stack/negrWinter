shader_type spatial;
// Morozov only. Old mixed batches contain untagged fixtures. Those retain
// the original material response and the exact shared architecture textures.
#include "atlas.gdshaderinc"
#include "glazing.gdshaderinc"
uniform sampler2D plaster : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D metal : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D joinery_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D joinery_nor_gl : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D joinery_arm : filter_linear_mipmap, repeat_disable;
uniform sampler2D cladding_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cladding_nor_gl : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D cladding_arm : filter_linear_mipmap, repeat_disable;
uniform float night = 0.;
varying flat float finish;
varying flat float group_id;
varying vec3 position_m;
varying vec2 metres;
varying vec2 mapped;

#include "res://native/vegetation/cloth.gdshaderinc"
void vertex() {
	finish = floor(UV.x);
	group_id = round(UV.y/16.);
	mapped = vec2((fract(UV.x)-.5)*8.,UV.y-group_id*16.);
	vec3 axis = abs(NORMAL.y)>.92 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(axis,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	vec3 p = VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	metres = vec2(dot(p,TANGENT),dot(p,BINORMAL));
	position_m = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if (finish==10. && UV.y<0.) VERTEX += lift_fabric(VERTEX,MODEL_MATRIX,TIME,-UV.y);
	// Retract only the depth component into the matching backing. UVs,
	// sill position and trim width remain fixed. No alpha, noise or discard.
	if (group_id>0. && group_id<9.) {
		int face = (int(group_id)-1)&3;
		vec3 outwards = face==0 ? vec3(0.,0.,1.) : face==1 ? vec3(1.,0.,0.) :
			face==2 ? vec3(0.,0.,-1.) : vec3(-1.,0.,0.);
		float d = length((MODELVIEW_MATRIX*vec4(0.,6.3,0.,1.)).xyz);
		float fade = group_id<=4. ? smoothstep(37.,61.,d) : smoothstep(74.,100.,d);
		vec3 target = VERTEX+outwards*(9.93-dot(outwards,VERTEX));
		target.xz = clamp(target.xz,vec2(-9.95),vec2(9.95));
		VERTEX = mix(VERTEX,target,fade);
	}
}

void fragment() {
	vec3 paint = COLOR.rgb*COLOR.rgb;
	vec3 tint = paint;
	float distance_m = length(VERTEX);
	float detail = 1.-smoothstep(16.,48.,distance_m);
	float rough = .77;
	vec3 normal = vec3(.5,.5,1.);
	vec3 arm = vec3(1.,rough,0.);
	float shiny = 0.;
	vec3 light = vec3(0.);
	int slot = int(finish);
	if (slot==27) {
		vec2 st = vec2(metres.x,-metres.y);
		PlateUV a = plate_uv(st/1.90,3);
		vec3 brick = plate_colour(cladding_diffuse,a);
		arm = plate_detail(cladding_arm,a);
		normal = plate_detail(cladding_nor_gl,a);
		float soak = texture(water_spots,st*vec2(.72,.125)).r;
		float drip = exp(-abs(position_m.y-3.12)*2.3)+exp(-abs(position_m.y-5.83)*2.8);
		tint = paint*(.20+brick*2.26)*(1.-.61*soak*drip);
		tint *= .55+.45*smoothstep(.46,1.35,position_m.y);
		rough = clamp(.76*arm.g+.14,.44,.94);
	} else if (slot>=23 && slot<=26) {
		vec2 q = vec2(mapped.x/6.+.5,mapped.y);
		vec2 gap = min(q,1.-q);
		float edge = min(gap.x,gap.y);
		float seed = (group_id-9.)*.117;
		float side = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float spots = texture(water_spots,metres*.82).r;
		float frost = (1.-smoothstep(.0,.126,edge))*(.23+.77*spots);
		vec3 image = winter_reflection(ray,night,clamp(.55+spots*1.7+distance_m*.036,.5,4.4));
		vec2 slope = vec2(dot(TANGENT,VIEW),dot(BINORMAL,VIEW))/max(.35,abs(dot(NORMAL,VIEW)));
		vec3 room = interior_at(q,slope,slot==26 ? -seed : seed,distance_m*.002,detail);
		vec3 back = slot==23 ? vec3(.052,.146,.156)*(.57+.53*seed+.35*q.y) : room*.28;
		tint = mix(back,image,.25+.56*side);
		light = image*(.105+.22*side);
		if (slot>=25) light += vec3(1.,.707,.426)*(.138+room*1.53)*(.82+.37*night)*(1.-side);
		if (slot==23) {
			vec2 pane = vec2(q.x,q.y*1.6);
			float mesh = min(abs(fract((pane.x+pane.y)*24.)-.5),abs(fract((pane.x-pane.y)*24.)-.5));
			tint *= 1.-.27*(1.-smoothstep(.02,.07,mesh))*(1.-smoothstep(.009,.026,fwidth(q.y)));
			tint *= vec3(.63,.92,.93);
			light += vec3(.002,.015,.022)*(1.-night);
		}
		if (slot==23) light += vec3(.34,.21,.09)*night*smoothstep(.65,1.,q.y);
		float seal = smoothstep(.004,.038,edge);
		tint = mix(vec3(.012),mix(tint,vec3(.48,.59,.64),frost*.46),seal);
		light *= seal*(1.-.72*frost);
		rough = .115+.43*frost+.17*spots;
		arm.r = .48+.52*smoothstep(.0,.17,edge);
	} else if (group_id==0. || slot==3 || slot==4) {
		if (slot==1 || slot==6) {
			vec2 st = metres*.4;
			shiny = .48;
			rough = .39;
			if (detail>0.) {
				tint *= mix(1.,.72+1.6*texture(metal,st).g,detail);
				normal = texture(metal_n,st).rgb;
				arm = texture(metal_arm,st).rgb;
				if (slot==6) {
					float rust = smoothstep(.36,.77,arm.g+.18*(1.-arm.r));
					tint = mix(tint,vec3(.28,.072,.022)*arm.r,rust*detail);
					rough = mix(.41,.94,rust);
					shiny *= 1.-rust;
				}
			}
		} else if (slot==2) {
			rough = .15;
			shiny = .2;
			light = tint*(.27+.68*pow(1.-max(dot(NORMAL,VIEW),0.),3.));
		} else if (slot==3) {
			light = tint*(.63+.72*night);
			rough = .27;
		} else if (slot==4) {
			rough = .93;
		} else if (detail>0.) {
			tint *= mix(1.,.46+1.27*texture(plaster,metres).r,detail);
			normal = texture(plaster_n,metres).rgb;
			arm = texture(plaster_arm,metres).rgb;
			if (slot==5) {
				float wear = texture(water_spots,metres*vec2(.86,.39)).r;
				float run = texture(water_spots,metres*vec2(1.42,.117)).r;
				float clean = smoothstep(0.,1.71,position_m.y);
				float flake = smoothstep(.59,.84,wear+.27*run+.22*(1.-clean));
				tint = mix(tint,vec3(.183,.077,.029),flake*.56);
				tint *= .68+.32*clean;
				tint *= 1.-.29*run;
				tint *= mix(1.,.59+.7*wear,detail);
				rough = .39+.31*wear;
			}
		}
		rough = mix(rough,clamp(arm.g,.2,.94),detail*.6);
	} else if (slot==2) {
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float side = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
		float dirt = texture(water_spots,metres*.64).r*detail;
		vec3 image = winter_reflection(ray,night,clamp(log2(distance_m*.073)+dirt,.5,4.6));
		float cell = lot_noise(vec3(floor(metres.x*.95),floor(position_m.y/3.15),floor(position_m.z)));
		tint = mix(paint*.38,image,.36+.42*side)*(.7+.36*cell+.21*dirt);
		light = image*(.18+.24*side);
		if (detail>.0) {
			vec2 opening = fract(metres*vec2(.51,.48));
			vec2 behind = VIEW.xy/max(.38,abs(dot(NORMAL,VIEW)));
			vec3 room = interior_at(opening,behind,cell,distance_m*.003,detail);
			tint += room*.085*detail;
			light += vec3(.53,.32,.15)*night*step(.74,cell)*(.22+room)*detail;
			light += vec3(.017,.026,.041)*night*detail*(.59+.41*cell);
		}
		rough = .14+.31*dirt;
		shiny = .09;
	} else if (slot==14) {
		tint = vec3(.018,.016,.014);
		rough = .91;
	} else {
		bool imported = slot>=11 && slot<=15;
		bool profile = slot==15 || slot==17 || slot==18 || slot==21 || slot==22;
		bool tile = slot==16;
		bool wood = slot==12;
		bool stone = slot==0 || slot==11 || slot==20;
		bool fresh = slot==19 || slot==22;
		int cell = tile ? 0 : wood ? 2 : slot==17 || slot==18 ? 2 : slot==21 ? 0 : 1;
		vec2 uv = imported ? mapped : vec2(metres.x,-metres.y)/(tile ? 3. : 2.);
		if (slot==18) uv = uv.yx;
		PlateUV addr = plate_uv(uv,cell);
		detail = 1.-smoothstep(27.,79.,distance_m);
		if (stone) {
			vec2 st = vec2(metres.x,-metres.y)*.65;
			if (imported) st = mapped*2.6;
			vec3 grain = texture(plaster,st).rgb;
			tint *= mix(vec3(.95),vec3(.30)+1.74*grain,detail);
			if (detail>0.) {
				normal = texture(plaster_n,st).rgb;
				arm = texture(plaster_arm,st).rgb;
			}
			rough = clamp(arm.g,.66,.96);
		} else {
			vec3 photo = profile ? plate_colour(cladding_diffuse,addr) : plate_colour(joinery_diffuse,addr);
			if (detail>0.) {
				normal = profile ? plate_detail(cladding_nor_gl,addr) : plate_detail(joinery_nor_gl,addr);
				arm = profile ? plate_detail(cladding_arm,addr) : plate_detail(joinery_arm,addr);
				if (slot==18) {
					normal.xy = mix(normal.yx,vec2(.5),addr.mean);
					float joint = joint_coverage(abs(fract(position_m.y/.39+.5)-.5)*.39,.012,fwidth(position_m.y));
					photo *= 1.-.68*joint;
					arm.r *= 1.-.48*joint;
				}
			}
			float luma = dot(photo,vec3(.34,.52,.14));
			if (tile) {
				tint = photo*(.48+1.82*paint);
				rough = clamp(arm.g,.58,.94);
			} else if (wood) {
				tint = mix(paint*(.51+1.42*luma),photo,.31);
				rough = .42+.43*arm.g;
			} else if (profile) {
				tint = paint*(.15+(cell==1 ? 4.26*photo.r : 3.6*luma));
				rough = .23+.43*arm.g;
				shiny = .14+.31*arm.b;
			} else {
				float wear = slot==6 ? .86 : slot==13 ? .54 : fresh ? .04 : .24;
				float rust = smoothstep(.03,.24,photo.r-photo.b)*wear;
				vec3 coat = paint*(.52+1.3*luma);
				if (slot==13) coat = mix(coat,vec3(.21,.26,.28)*(.41+1.71*luma),.71);
				tint = mix(coat,photo,rust);
				rough = mix(fresh ? .32 : .39,.53*arm.g+.42,rust+.16);
				shiny = (.28+.29*arm.b)*(1.-rust);
			}
		}
		float wet = .31*(1.-smoothstep(.0,1.43,position_m.y))*detail;
		tint *= 1.-wet*(.63+.37*arm.r);
		arm.r *= .72+.28*smoothstep(.0,.37,position_m.y);
	}
	if (group_id==0. && slot!=3 && slot!=4) {
		float grime = 1.-smoothstep(.0,.64,position_m.y);
		tint *= 1.-.43*grime*detail;
		arm.r *= 1.-.54*grime;
	}
	// Street and court are both sheltered immediately behind the fascia.
	if (abs(position_m.x)<2.56 && position_m.z>3. && position_m.z<8.) {
		float occluded = 1.-smoothstep(.71,2.06,position_m.y);
		tint *= 1.-occluded*.61;
		arm.r *= 1.-occluded*.62;
	}
	ALBEDO = tint;
	ROUGHNESS = rough;
	METALLIC = shiny;
	AO = mix(1.,arm.r,detail);
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = detail*(group_id==0. ? .43 : .62);
	EMISSION = light;
}
