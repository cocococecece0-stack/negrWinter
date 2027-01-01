shader_type spatial;
#include "res://native/environment/conditions.gdshaderinc"
#include "res://native/environment/open_air.gdshaderinc"

// One material for the entire street batch. Each box face has a constant
// orientation, so one planar sample suffices even for vertical metal panels.
uniform sampler2D asphalt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_r : repeat_enable, filter_linear_mipmap;
uniform sampler2D metal : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D snow : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D snow_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D snow_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D ruts : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ruts_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ruts_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D cement : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cement_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cement_arm : repeat_enable, filter_linear_mipmap;
uniform float rain_wetness : hint_range(0.,1.) = 0.;
uniform float frost = 0.;
uniform bool obsidian = false;
uniform bool canal = false;
uniform bool winter_night = false;
uniform bool boulevard_night = false;
varying flat float kind;
varying flat float top;
varying vec3 world;
varying vec2 metres;
varying vec3 tint;
#include "res://native/morozov_ground.gdshaderinc"

void vertex(){
	kind = round(dot(INSTANCE_CUSTOM.rg,vec2(4.,5.)));
	tint = COLOR.rgb;
	vec3 pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world = pos;
	top = NORMAL.y;
	vec3 axis = abs(NORMAL.y)>.5 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	vec3 across = cross(axis,NORMAL);
	metres = vec2(dot(pos,across),dot(pos,axis));
	TANGENT = across;
	BINORMAL = axis;
}
#include "res://native/morozov_facades/ironwork.gdshaderinc"
void fragment(){
	float distance_m = length(VERTEX);
	// PR83 stores retained surface water separately from active rainfall.
	float film_level = frost>0. ? 0. : coastal_film(world,world_film.y);
	float near_detail = 1.-smoothstep(30.,92.,distance_m);
	vec3 radiance = vec3(0.);
	float metalness = 0.;
	float occlusion = 1.;
	vec3 colour = tint;
	float rough = .84;
	vec3 bump = vec3(.5,.5,1.);
	float strength = .48;
	if(kind > .5 && kind < 1.5){
		vec2 st = metres * (frost>0. && top>.5 && world.y<0. ? 1./3. : .44);
		colour = texture(asphalt,st).rgb * vec3(.81,.89,.96);
		float damp = smoothstep(.35,.74,texture(asphalt_r,metres*.071).r);
		float aggregate = texture(asphalt_r,st).r;
		rough = mix(.21,.72,aggregate) * mix(1.,.65,damp);
		colour *= 1.-.23*damp;
		if(distance_m<92.) bump = texture(asphalt_n,st).rgb;
		strength = .67;
		float puddle = 0.;
		if(film_level>.001) {
			// Separate metre-scale depressions from the grain of the scan.
			// Sample the same filtered basin as the camera moves up the street.
			float basin = textureLod(asphalt_r,metres*vec2(.036,.021),4.).r;
			float depth = smoothstep(.731,.803,basin);
			float flatness = smoothstep(.89,.995,top);
			// The scan's normal valleys and fine aggregate catch the film
			// during dry-down. A steep face can be wet but cannot pool.
			float groove = smoothstep(.017,.115,length(bump.xy-.5))*(1.-aggregate*.63);
			// Wear follows the traffic axis; don't stretch one UV set across
			// both lanes at an intersection.
			vec2 road_pos = abs(mod(world.xz+50.,100.)-50.);
			float lane = min(road_pos.x,road_pos.y);
			float rubber = 1.-smoothstep(.11,.45,abs(abs(lane-3.1)-.81));
			float runoff = smoothstep(5.65,6.86,lane);
			depth = clamp(depth+.26*runoff-.18*rubber,0.,1.);
			colour *= 1.-.095*rubber*near_detail;
			float sheet = clamp(film_level*(.78+.37*groove+.19*depth),0.,1.)*near_detail;
			depth *= flatness;
			puddle = smoothstep(.31,.85,depth+.09*aggregate)*smoothstep(.24,.92,sheet);
			rough = mix(rough,.46,sheet*.74);
			rough = mix(rough,.105,puddle);
			colour *= (1.-.14*sheet)*mix(1.,.66,puddle);
			strength *= 1.-.73*puddle;
		}
		if (boulevard_night) {
			// Wet aggregate keeps a cool, broken reflection between the lamps.
			rough = max(rough,mix(.354,.11,puddle));
			colour *= vec3(.61,.78,1.);
		}
		// Ripples are anchored in street metres. Suppress at grazing angles
		// and in the distance so the rings never become a flickering grid.
		if (puddle>.02 && distance_m<22.) {
			vec2 patch_uv = metres*1.8;
			vec2 cell = floor(patch_uv);
			vec2 noise = fract(cell*vec2(.1031,.11369));
			noise += dot(noise,noise.yx+19.19);
			vec2 seed = fract(vec2(noise.x*noise.y,noise.x+noise.y));
			vec2 delta = fract(patch_uv)-(.36+.28*seed);
			float r = length(delta);
			float age = fract(TIME*1.25+seed.x);
			float ring = (r-.31*age)*22.;
			float wave = ring*max(0.,1.-abs(ring))*(1.-age)*smoothstep(0.,.085,age);
			float visibility = (1.-smoothstep(8.,22.,distance_m))*smoothstep(.08,.36,dot(NORMAL,VIEW));
			float ripple = wave*puddle*visibility*world_film.x;
			bump.xy += delta/max(r,.001)*ripple*.22;
			rough += .09*abs(ripple);
			// Reflect the actual 100 m lamp grid in the mean street plane.
			// World-space breakup stays on the ground. A grazing fade keeps
			// the far end continuous rather than clamping the reflected angle.
			vec3 eye = CAMERA_POSITION_WORLD-world;
			vec2 slope = -eye.xz/max(.2,eye.y);
			float grazing = smoothstep(.075,.22,eye.y/distance_m);
			float breakup = textureLod(snow,metres*vec2(.135,.31),2.).r-.68;
			vec2 hit = world.xz+slope*5.96+vec2(breakup*1.36,breakup*2.7);
			vec2 lamp = abs(mod(hit+50.,100.)-50.);
			vec2 separation = vec2(lamp.x-6.8,abs(lamp.y-29.)-10.)*vec2(.83,.19);
			float halo = 1./(1.+dot(separation,separation));
			float film = mix(.49,puddle,.61)*clamp(1.+1.22*breakup+1.47*(aggregate-.77),.53,1.38)*grazing;
			radiance += vec3(1.,.52,.19)*halo*film*(boulevard_night ? .84 : .19);
			vec2 shop = abs(mod(world.xz+slope*4.4+50.,100.)-50.);
			float strip = 1.-smoothstep(.2,3.3,abs(min(shop.x,shop.y)-18.));
			float ribs = .73+.21*cos(max(shop.x,shop.y)*1.94);
			// Broad reflection of the facade cornice, softened as the ray
			// footprint grows. No stochastic jitter or screen-space sampling.
			vec2 wall_hit = abs(mod(world.xz+slope*3.36+50.,100.)-50.);
			float fascia = abs(min(wall_hit.x,wall_hit.y)-18.);
			float window = smoothstep(12.,20.,max(wall_hit.x,wall_hit.y));
			float band = (1.-smoothstep(.35,2.46,fascia))*window;
			float swell = smoothstep(.38,.89,puddle)*visibility;
			radiance += vec3(.51,.245,.102)*band*swell*(boulevard_night ? .57 : .12);
			rough = mix(rough,.135,swell*.8);
			radiance += vec3(.047,.155,.23)*strip*ribs*film*visibility;
		}
		if (film_level>.001) {
			vec2 block = abs(mod(world.xz+50.,100.)-50.);
			float curb = min(block.x,block.y);
			float drain = smoothstep(6.42,6.86,curb)*film_level;
			if (curb>5.42 && world.x>6500. && world.x<10000. && distance_m<19.) {
				vec2 inlet = coastal_inlet(world.xz);
				float radius = length(inlet*vec2(1.14,.31));
				float stream = (1.-smoothstep(.1,1.02,radius))*film_level*near_detail;
				// Convergence and capillary breaks, anchored to each grate.
				float wave = sin(radius*32.+TIME*6.4+aggregate*3.);
				bump.xy += vec2(.024,.044)*stream*wave*world_film.x;
				drain = max(drain,stream*(.67+.32*aggregate));
			}
			colour *= 1.-.41*drain;
			rough = mix(rough,min(rough,.28),drain);
		}
		if(frost>0. && top>.5 && world.y<0.) rough = max(rough,.52);
		if(frost>0. && top>.5 && world.y<0. && distance_m<92.) {
			road_frost(world.xz,metres,near_detail,aggregate,damp,colour,rough,bump,strength,occlusion);
			recent_pressure(world.xz,max(length(dFdx(metres)),length(dFdy(metres))),distance_m,
				smoothstep(.26,.78,rough),colour,rough,bump,occlusion);
			inspection_lid(world.xz,max(length(dFdx(metres)),length(dFdy(metres))),aggregate,
				frost,colour,rough,bump,metalness,occlusion);
		}
	} else if(kind > 1.5 && kind < 2.5){
		vec2 st = metres*(frost>0. ? .5 : .52);
		colour *= .63 + .56*texture(snow,st).rgb;
		if(distance_m<92.) bump = texture(snow_n,st).rgb;
		float drift = texture(snow,metres*.037).r;
		if(frost>0. && distance_m<92.) {
			vec2 tread = texture(snow_arm,st).rg;
			rough = tread.g;
			occlusion = tread.r;
			colour *= .7+.9*drift;
		}
		colour *= .62+.53*drift;
		if (frost>0. && top>.5 && world.y<0.) {
			float px = max(length(dFdx(metres)),length(dFdy(metres)));
			winter_path(world.xz,px,distance_m,frost,service_area(world.xz),drift,false,colour,rough,bump,occlusion);
		} else if (top>.5 && world.y<0. && distance_m<64.) {
			vec2 block = abs(mod(world.xz+50.,100.)-50.);
			vec2 foot = abs(block-vec2(12.));
			float path = min(foot.x,foot.y);
			float footfall = 1.-smoothstep(.89,1.72,path+.73*(drift-.67));
			float grit = texture(asphalt_r,metres*.197).r;
			float compact = footfall*near_detail*(.49+.36*grit);
			colour *= (1.-compact*vec3(.27,.31,.35))*(.83+.25*grit);
			rough -= .28*compact;
		}
		rough += .19*drift-.08;
		strength = frost>0. && top>.5 && world.y<0. ? .71 : .28;
	} else if(kind > 2.5 && kind < 3.5){
		vec2 st = metres/2.5;
		float grain = dot(texture(metal,st).rgb,vec3(.21,.72,.07));
		colour *= .68 + 1.7*grain;
		if(distance_m<92.) bump = texture(metal_n,st).rgb;
		vec2 arm = texture(metal_arm,st).rg;
		occlusion = arm.r;
		rough = .26+.55*arm.g;
		metalness = .28;
	} else if(kind > 4.5){
		radiance = (winter_night || boulevard_night) ? vec3(1.9,.89,.27) : vec3(0.);
		rough = .32;
	} else if(kind > 3.5){
		vec2 st = metres*(obsidian ? .5 : frost>0. ? 1./2.1023 : 1.);
		vec3 stone = texture(cement,st).rgb;
		colour *= .48+1.35*stone;
		rough = .79;
		if(distance_m<92.) {
			bump = texture(cement_n,st).rgb;
			vec2 arm = texture(cement_arm,st).rg;
			occlusion = arm.r;
			rough = mix(rough,clamp(arm.g,.36,.96),near_detail);
		}
		if (frost>0. && world.y<.02 && distance_m<72.) {
			// One-metre precast kerbstones. The same joint turns down
			// both faces. Snow only caps the upper edge of the kerb.
			float width = max(.001,fwidth(world.z));
			float seam = abs(fract(world.z)-.5);
			float joint = (1.-smoothstep(.003,.01+width,seam))*.016/(.016+width);
			vec4 slab;
			vec4 data;
			float px = max(length(dFdx(metres)),length(dFdy(metres)));
			ground_plate(metres,vec2(0.,1.),2.,px,slab,data);
			float salt = smoothstep(.39,.59,slab.a+.2*stone.r+.27*(frost-.36));
			float foot = smoothstep(-.08,.007,world.y);
			vec3 block = mix(slab.rgb*vec3(.84,.96,1.09),vec3(.54,.63,.68),foot*salt*.81);
			colour = mix(colour,block*(.60+.40*foot)*(1.-.69*joint),near_detail);
			bump.xy = mix(bump.xy,data.rg,.64);
			occlusion = data.b*(1.-.51*joint);
			rough = mix(.58,data.a,foot);
		}
		if(obsidian) {
			// Keep the scanned mortar. Only the processional path carries inlay.
			colour *= vec3(.83,.81,.96)*(.56+.91*stone.g)*occlusion;
			rough = .15+.61*rough;
			strength = .76;
			if(top>.5 && world.y<.05 && world.z>0. && world.z<46.) {
				float aisle = abs(mod(world.x+50.,100.)-50.);
				float border = abs(aisle-2.72);
				float diamond = abs(fract((world.z+1.)/5.5)-.5)*1.18;
				float fillet = min(abs(border-.42),abs(border+diamond-.55));
				float px = max(.005,.65*fwidth(aisle)+.15*fwidth(world.z));
				float gilt = (1.-smoothstep(.024,.043+px,fillet))*.045/(.045+px);
				float wear = clamp(stone.r*1.5,.25,1.);
				float edge = 1.-smoothstep(.48,.54,border);
				colour *= mix(vec3(1.),vec3(.37,.46,.61),edge);
				colour *= 1.-.53*smoothstep(10.,16.,aisle);
				colour = mix(colour,vec3(.57,.32,.09)*wear,gilt);
				metalness = .57*gilt;
				rough -= .15*gilt;
				vec2 lamp = vec2(aisle-5.25,mod(world.z+.5,11.)-5.5);
				radiance = vec3(.16,.06,.014)*wear/(1.+dot(lamp,lamp)*.22);
			}
		} else if(canal && top>.5 && world.y<.03) {
			// River stone, staggered courses and bronze strips set into the bridge.
			vec2 block = vec2(abs(mod(world.x+50.,100.)-50.),abs(world.z));
			vec2 course = metres*vec2(.91,1.78);
			vec2 pixel = max(fwidth(course),vec2(.009));
			course.x += floor(course.y)*.5;
			vec2 edge = .5-abs(fract(course)-.5);
			vec2 seam = (1.-smoothstep(vec2(.006),.009+pixel,edge))*.018/(.018+pixel);
			float joint = max(seam.x,seam.y)*near_detail;
			colour *= mix(1.,.72+.53*stone.r,near_detail)*(1.-.65*joint);
			if(block.y<=10. && block.x<4.02) {
				float d = abs(block.x-2.93);
				float trim = 1.-smoothstep(.012,.036+pixel.x,abs(d-.19));
				colour = mix(colour,vec3(.04,.105,.117),1.-smoothstep(.17,.22,d));
				colour = mix(colour,vec3(.47,.235,.065),trim);
				metalness = .51*trim;
				rough -= .24*trim;
			}
			colour *= 1.-.33*(1.-smoothstep(0.,.95,abs(block.y-10.)))*step(4.,block.x);
		} else if(world.x>6500. && top>.5 && world.y<.03) {
			// Two-metre expansion joints and a darkened kerb. Footprints
			// match the four planters, even on a neighbouring streamed tile.
			vec2 paving = metres*.5;
			vec2 px = max(fwidth(paving),vec2(.003));
			vec2 seam = .5-abs(fract(paving)-.5);
			vec2 joint = (1.-smoothstep(vec2(.003),px+.005,seam))*.013/(.013+px);
			vec2 block = abs(mod(world.xz+50.,100.)-50.);
			float edge = min(block.x,block.y)-7.;
			vec2 pot = abs(block-vec2(11.,36.));
			float base = 1.-smoothstep(1.22,2.07,max(pot.x,pot.y));
			float grit = (1.-smoothstep(.0,.56,edge))*smoothstep(.06,.27,stone.r);
			colour *= 1.-near_detail*(.49*max(joint.x,joint.y)+.52*base+.29*grit);
			float trough = max(joint.x,joint.y);
			float wet = clamp(smoothstep(.2,.65,texture(cement,metres*.12).r)+.47*trough,0.,1.)*film_level;
			colour *= 1.-.27*wet;
			rough = mix(rough,.49-.086*trough,wet);
			if (boulevard_night) {
				vec2 lamp = vec2(block.x-6.8,abs(block.y-29.)-10.);
				float glow = 1./(1.+.19*dot(lamp,lamp));
				radiance += glow*vec3(.205,.09,.034)*(.48+.92*stone.r)*near_detail;
			}
		}
	} else if (film_level>.001 && top>.5 && world.y<0.) {
		float wear = smoothstep(.65,.85,texture(asphalt_r,metres*.47).r);
		colour *= 1.-.48*wear*near_detail*film_level;
		rough = mix(rough,.35+.19*wear,film_level);
	} else if(frost>0. && top>.5 && world.y<0. && distance_m<72.) {
		float scuff = texture(asphalt_r,metres*.48).r;
		float wear = smoothstep(.65,.84,scuff)*near_detail;
		colour *= (.78-.57*wear);
		rough = .73+.19*wear;
		// A zebra is paint, not an opaque plate above the wheel lanes.
		// Use the existing concrete/asphalt roughness as the chip mask,
		// and leave the snow, primary tread normals and puddles untouched.
		vec2 block = abs(mod(world.xz+50.,100.)-50.);
		float lane = min(block.x,block.y);
		float track = 1.-smoothstep(.095,.30,abs(abs(lane-3.38)-.88));
		float chips = track*smoothstep(.61,.86,scuff)*(1.-smoothstep(20.,48.,distance_m));
		colour = mix(colour,vec3(.059,.068,.077),chips*.84);
		rough = mix(rough,.59, chips*.68);
	}
	if (frost>0. && top>.5 && world.y<.03 && distance_m<85.) {
		if (abs(world.x)<5. && abs(world.z)<20.) {
			float shadow = parked_occlusion(world.xz);
			float throat = (1.-smoothstep(2.12,3.26,abs(world.x)))*(1.-smoothstep(7.2,10.28,world.z))*smoothstep(.4,3.,world.z);
			colour *= (1.-.84*shadow)*(1.-.68*throat);
			occlusion *= 1.-.72*throat;
			occlusion *= 1.-shadow;
			rough = mix(rough,.86,shadow);
		}
		// Thaw cuts the windrow on the *road* side of the actual 7 m curb.
		// The existing scanned rut plate breaks up salt without rotating the normal.
		vec2 edge_xy = abs(mod(world.xz+50.,100.)-50.);
		float gutter = min(edge_xy.x,edge_xy.y);
		if (gutter>5.2 && gutter<7.46 && world.x<6000. && !canal && !obsidian) {
			vec2 bed = edge_xy.x<edge_xy.y ? world.zx : world.xz;
			vec2 grit_uv = bed*vec2(.149,.52);
			vec3 grains = textureLod(ruts,grit_uv,clamp(log2(max(1.,distance_m*.21)),0.,6.)).rgb;
			float lapse = smoothstep(7.6,11.,max(edge_xy.x,edge_xy.y))*(1.-smoothstep(38.,73.,distance_m));
			float vein = smoothstep(.05,.69,grains.g);
			float strip = 1.-smoothstep(.14,.84,abs(gutter-6.42+vein*.33));
			float grit = lapse*strip*(1.-.66*vein);
			float rim = lapse*(1.-smoothstep(.045,.27,abs(gutter-6.88+.36*(vein-.5))));
			colour *= 1.-vec3(.29,.36,.45)*grit;
			colour = mix(colour,grains*vec3(.81,.83,.87),rim*.51);
			rough = mix(rough,.44+vein*.32,grit);
			occlusion *= 1.-.17*grit;
		}
		// Compressed wheel pairs leave polished centres and rough ribs of
		// expelled slush. Fade at crossings, never stain a crosswalk or court.
		if (kind>.5 && kind<1.5 && gutter<6. && !canal && !obsidian && world.x<6000.) {
			vec2 along=edge_xy.x<edge_xy.y ? world.zx : world.xz;
			float binder=textureLod(ruts_arm,along*vec2(.073,.39),clamp(log2(max(1.,distance_m*.19)),0.,6.)).g;
			float band=smoothstep(8.,14.,max(edge_xy.x,edge_xy.y))*(1.-smoothstep(48.,83.,distance_m));
			float axle=abs(abs(gutter-3.41+(binder-.5)*.29)-.864);
			float polish=(1.-smoothstep(.065,.224,axle))*band;
			float bank=(1.-smoothstep(.04,.32,abs(axle-.36)))*smoothstep(.31,.83,binder)*band;
			colour=mix(colour,vec3(.185,.168,.144),bank*.44);
			colour*=1.-.32*polish;
			rough=mix(rough,.79,bank*.83);
			rough=mix(rough,.39+.19*binder,polish*.78);
		}
		// Static footplate positions match StreetStream.layout(), including
		// the absent inner posts in the starter cell.
		if (distance_m<26.) {
			float under = vehicle_contact(world.xz)*(1.-smoothstep(8.,13.,distance_m));
			colour *= 1.-.51*under;
			occlusion *= 1.-.75*under;
			vec2 cell = abs(mod(world.xz+50.,100.)-50.);
			float dz = abs(abs(cell.y-29.)-10.);
			if (max(abs(world.x),abs(world.z))<50.) dz = abs(cell.y-39.);
			float foot = length(vec2(cell.x-7.5,dz));
			float contact = (1.-smoothstep(.09,.51,foot))*(1.-smoothstep(18.,26.,distance_m));
			colour *= 1.-.58*contact;
			occlusion *= 1.-.86*contact;
		}
		if (rough<.38 && distance_m<37.) {
			vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
			vec3 n = normalize(vec3((bump.x-.5)*strength,1.,(.5-bump.y)*strength));
			vec3 ray = reflect(-eye,n);
			float f = .036+.68*pow(1.-clamp(dot(n,eye),0.,1.),5.);
			float smooth_ice = (1.-smoothstep(.18,.38,rough))*(1.-smoothstep(22.,37.,distance_m));
			radiance += (winter_night ? 1.42 : 1.17)*ice_image(ray,world.xz,float(winter_night),rough,distance_m)*f*smooth_ice;
		}
		if (winter_night && distance_m<19. && rough<.66) {
			vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
			vec2 tilt = (bump.xy-.5)*vec2(1.,-1.)*strength;
			float shine = socket_image(socket_a,world,eye,distance_m,tilt,rough)
				+socket_image(socket_b,world,eye,distance_m,tilt,rough);
			float film = 1.-smoothstep(.14,.66,rough);
			radiance += vec3(1.81,.986,.478)*shine*film*occlusion*(1.-smoothstep(13.,19.,distance_m));
		}
		if (winter_night) {
			// Broad indirect bounce. Direct and specular are evaluated by
			// the streamed spotlights at the lamp sockets, including on props.
			vec2 block = abs(mod(world.xz+50.,100.)-50.);
			float dz = abs(abs(block.y-29.)-10.);
			if(max(abs(world.x),abs(world.z))<50.) dz = abs(block.y-39.);
			vec2 d = vec2(block.x-6.1,dz);
			float pool = 1.-smoothstep(1.2,8.6,length(d));
			radiance += vec3(.19,.096,.037)*pool*near_detail*(.094+colour.r)*occlusion;
		}
	}
	// Water/ice (IOR 1.31–1.33) returns about 2% at normal incidence.
	SPECULAR = frost>0. && top>.5 && world.y<.03 ? .26 : .5;
	ALBEDO = colour;
	AO = mix(1.,occlusion,near_detail);
	METALLIC = metalness;
	EMISSION = radiance;
	ROUGHNESS = rough;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = strength*near_detail;
}
