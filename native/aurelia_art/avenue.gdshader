shader_type spatial;
#include "res://native/environment/conditions.gdshaderinc"
#include "bays.gdshaderinc"
#include "res://native/xinhai_surfaces/ripples.gdshaderinc"
#include "fixtures.gdshaderinc"
uniform sampler2D parcels : filter_nearest, repeat_disable;
uniform sampler2D macro_asphalt : filter_linear_mipmap, repeat_enable;
uniform sampler2D aggregate_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D aggregate_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D aggregate_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D slab_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slab_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slab_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D masonry_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D masonry_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D masonry_arm : filter_linear_mipmap, repeat_enable;
uniform vec3 horizon : source_color;
uniform float paver_span = 1.8;
uniform float wet;
uniform float night;
uniform bool joinery = false;
varying flat float kind;
varying flat float top;
varying vec3 world;
varying vec2 metres;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz - vec3(8000.,0.,0.);
	BINORMAL = abs(NORMAL.y)>.5 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = cross(BINORMAL,NORMAL);
	metres = vec2(dot(world,TANGENT),dot(world,BINORMAL));
	top = NORMAL.y;
	kind = joinery ? UV.x : round(dot(INSTANCE_CUSTOM.rg,vec2(4.,5.)));
	if (joinery && UV.x<-.5){
		TANGENT = normalize(COLOR.rgb*2.-1.);
		BINORMAL = cross(NORMAL,TANGENT)*(COLOR.a*2.-1.);
		kind = -1.;
	}
}
vec4 block(vec2 cell,vec2 quadrant){
	ivec2 at = ivec2(vec2(30.)+2.*cell+step(vec2(0.),quadrant));
	return texelFetch(parcels,clamp(at,ivec2(0),ivec2(61)),0);
}
// Intersect the reflected eye ray against the actual four lots. Use the
// same unit pitches, signed tangent and suite seed as the facade itself.
vec3 image_in_film(vec3 r,vec2 tile,vec2 local,float blur){
	vec2 inv = sign(r.xz)/max(vec2(.0001),abs(r.xz));
	float nearest = 200.;
	vec2 panel = vec2(0.);
	float seed = 0.;
	float y = 0.;
	for (int i=0;i<4;i++) {
		vec2 side = vec2((i&1)==0 ? -1. : 1.,i<2 ? -1. : 1.);
		vec4 dims = block(tile,side);
		vec2 start = local-29.*side;
		vec2 t0 = (-dims.xy-start)*inv;
		vec2 t1 = (dims.xy-start)*inv;
		vec2 enter = min(t0,t1);
		vec2 leave = max(t0,t1);
		float d = max(enter.x,enter.y);
		float h = world.y+d*r.y+.09;
		if(d<=.0 || d>min(leave.x,leave.y) || h<dims.a || h>dims.z || d>=nearest) continue;
		nearest = d;
		bool east = enter.x>enter.y;
		vec2 normal = east ? vec2(-sign(r.x),0.) : vec2(0.,-sign(r.z));
		float half_width = east ? dims.y : dims.x;
		float across = dot(start+r.xz*d,vec2(normal.y,-normal.x));
		float panes = reflected_bays(tile,side*.5+.5);
		panel = vec2((.5+.5*across/half_width)*panes,h<4.95 ? h/4.95 : h/3.15);
		seed = lot_hash(100.*tile+29.*side+normal);
		y = h;
	}
	if(nearest==200.) return horizon*(.42+.36*smoothstep(.0,.54,r.y));
	vec3 bulbs = tenancy(floor(panel),seed,night);
	if(y<4.95) bulbs = max(bulbs,vec3(.62,.36,.181));
	vec2 trim = abs(fract(panel)-.5);
	float mask = 1.-smoothstep(.354,.495,max(trim.x,trim.y));
	return horizon*.098+bulbs*(.24+1.05*night)*mix(mask,.44,blur);
}
float spill(vec2 delta,vec3 eye,vec2 slope,float rough){
	// 1.14 m emitter aligned with the cantilever in each district.
	vec3 ray = vec3(delta.x,5.765-world.y,delta.y);
	vec2 h = normalize(normalize(ray)+eye).xz-slope;
	vec2 forward = normalize(eye.xz+vec2(.00001));
	vec2 error = vec2(dot(h,vec2(forward.y,-forward.x)),dot(h,forward));
	error /= vec2(.053,.117)+rough*rough*.33;
	return (1.-smoothstep(6.,15.,length(ray.xz)))/pow(1.+dot(error,error),2.);
}
// Distances in metres from the actual supports in aurelia_street.gd.
// Exclude the omitted litter basket beside the station.
float furniture_contact(vec2 p,vec2 side,vec2 tile){
	vec2 seat = abs(side-vec2(10.6,21.))-vec2(.18,.94);
	float near_base = length(max(seat,vec2(0.)));
	float basket = length(side-vec2(10.6,23.4))-.26;
	if (tile==vec2(0.) && p.x<0. && p.y>0.) basket = 10.;
	near_base = min(near_base,min(basket,length(side-vec2(7.95,13.))-.136));
	near_base = min(near_base,length(max(abs(side-vec2(11.,36.))-1.38,vec2(0.))));
	vec2 lamp = side-vec2(7.5,side.y<29. ? 19. : 39.);
	near_base = min(near_base,length(lamp)-.16);
	return 1.-smoothstep(.0,.46,near_base);
}
void fragment(){
	float moisture = world_film.y;
	vec2 tile = round(world.xz*.01);
	vec2 p = world.xz-tile*100.;
	vec2 side = abs(p);
	float lane = min(side.x,side.y);
	float d = length(VERTEX);
	float detail = 1.-smoothstep(33.,96.,d);
	bool ground = top>.5 && world.y<.16;
	bool line = ground && (joinery ? kind==5. : kind==0.) && lane<7.06;
	bool road = !joinery && kind==1.;
	bool deck = joinery && kind==1.;
	vec3 paint = joinery ? COLOR.rgb*COLOR.rgb : COLOR.rgb;
	vec3 base = paint;
	vec3 glow = vec3(0.);
	float rough = .68;
	float metal = 0.;
	float ao = 1.;
	vec3 n = vec3(.5,.5,1.);
	float amplitude = .66;
	vec4 aerial = texture(macro_asphalt,(metres+vec2(3.45,11.1))/30.);
	if(joinery && kind==-1.) {
		fixture(UV,moisture,base,n,ao,rough,metal);
		amplitude = .94;
	} else if(joinery && kind==11.) {
		// Reflective film responds most strongly near the viewing axis.
		float axial = max(.0,dot(NORMAL,VIEW));
		float return_lobe = axial*axial*axial*axial;
		glow = paint*night*(.047+.45*return_lobe);
		rough = .38-.075*moisture;
	} else if(ground && d>96.) {
		// At this distance use only the low frequencies of the 30 m scan.
		float falloff = .79+.42*aerial.b;
		base = line ? paint*.64 : (road ? vec3(.071,.078,.085) : vec3(.231,.222,.204));
		base *= falloff*(1.-.424*moisture);
		rough = mix(.78,.43,moisture);
	} else if(ground && (road || line || (!joinery && kind==4.) || (joinery && kind==0.))) {
		vec4 dims = block(tile,p);
		vec2 shade_edge = abs(side-29.)-dims.xy;
		float edge = max(shade_edge.x,shade_edge.y);
		float roof = (1.-smoothstep(-.77,1.21,edge))*step(1.,dims.z);
		float plaza = 1.-step(.01,length(abs(tile-2.)-2.));
		vec2 stop = abs(p-vec2(12.7,-27.8))-vec2(1.12,3.);
		float cover = plaza*(1.-smoothstep(-.34,.42,max(stop.x,stop.y)));
		vec2 column = abs(side-(29.+sign(side-29.)*(dims.xy-1.)));
		float foot = (1.-smoothstep(.42,1.31,length(column)))*step(1.,dims.a);
		float viaduct = abs(world.x+10.);
		float cap = (1.-smoothstep(1.48,2.36,viaduct))*step(abs(world.z),230.);
		vec2 platform = abs(world.xz-vec2(-13.25,26.))-vec2(1.23,9.85);
		cover = max(cover,1.-smoothstep(-.38,.61,max(platform.x,platform.y)));
		vec2 kiosk = abs(world.xz-vec2(-11.,26.));
		cover = max(cover,1.-smoothstep(3.,3.54,max(kiosk.x,kiosk.y)));
		float pier = length(vec2(viaduct,mod(world.z+10.,20.)-10.));
		foot = max(foot,cap*(1.-smoothstep(.38,1.17,pier)));
		float exposure = 1.-max(roof,max(cover,cap*.82));
		float water = moisture*(.065+.935*exposure);
		// Drainage raises the waterline first in scanned depressions, then
		// towards the wheel paths and paver joints. High crowns stay coarse.
		float level = smoothstep(.07,.92,moisture)*exposure;
		float shadow = 1.-.65*foot-.18*roof;
		vec2 uv = metres*(road || line ? .5 : 1./paver_span);
		vec3 arm;
		float pond = 0.;
		if(road || line) {
			vec3 grain = texture(aggregate_diff,uv).rgb;
			arm = texture(aggregate_arm,uv).rgb;
			n = texture(aggregate_nor_gl,uv).rgb;
			float crack = (1.-smoothstep(.272,.348,aerial.b))*smoothstep(.0,.47,.84-aerial.a);
			float trough = abs(abs(lane-3.42)-.91);
			float rut = 1.-smoothstep(.074,.46,trough+.12*(aerial.a-.49));
			float kerb = smoothstep(5.6,6.97,lane);
			// Drainage falls towards each grate rather than a screen-space decal.
			float along = max(side.x,side.y);
			float grate = length(vec2(lane-6.54,min(abs(along-15.3),abs(along-44.3))));
			float relief = texture(aggregate_arm,vec2(-uv.y,uv.x)*.38).g;
			float low = 1.-aerial.a+.062*kerb+.076*rut+.104*(1.-arm.r)-.21*(1.-smoothstep(.2,1.69,grate));
			float head = low+.24*(relief-arm.g)+.196*level;
			pond = smoothstep(.643,.766,head)*smoothstep(.04,.42,water)*(1.-.45*crack);
			base = mix(grain,vec3(dot(grain,vec3(.28,.56,.16))),.74)*vec3(.69,.724,.78);
			base *= (.53+1.12*aerial.b)*(1.-.30*rut)*(1.-.47*crack);
			// Rubber deposits start on the approach to each stop bar. The
			// aggregate and plate height interrupt the narrow tread shoulders.
			// The stop bar is on the incoming half of the road only.
			// Rotate the offset with the four signal arms; the two sealed
			// lift approaches have no stop bar or braking deposit.
			float inbound = side.y>side.x ? p.x*sign(p.y) : -p.y*sign(p.x);
			float controlled = (tile.y==-1. && (tile.x==0. || tile.x==1.)) ? 0. : 1.;
			float approach = controlled*step(.1,inbound)*smoothstep(10.6,11.4,along)*(1.-smoothstep(13.,22.,along));
			float tire = approach*(1.-smoothstep(.05,.135,trough+.07*(aerial.r-.5)));
			float chips = smoothstep(.05,.31,arm.g-relief+.44*(1.-arm.r));
			float grit = smoothstep(.14,.59,1.-arm.r+.33*crack);
			base *= 1.-detail*(.32*tire*(1.-chips)+.26*kerb*grit);
			base *= 1.-.38*detail*(1.-smoothstep(.32,.86,grate));
			if(line) {
				float damage = (.27+.32*rut+.22*tire)*chips+.23*tire;
				float wear = smoothstep(.13,.48,arm.r*.52+aerial.a*.67-1.47*crack-.18*rut-detail*damage);
				base = mix(base,paint*.69,wear);
			}
			n.xy += (aerial.xy-.53)*.74;
			// A narrow repair bed beside the ironwork. Keep the aggregate
			// porous until the separate pool test below actually fills a low.
			float joint=smoothstep(.22,.46,grate)*(1.-smoothstep(.48,.56,grate));
			float tar=detail*joint*smoothstep(.04,.32,crack+grit*.47);
			base*=1.-.34*tar;
			rough = mix(clamp(arm.g,.62,.91),.43+.21*arm.g,water)-.105*tar;
			if(line) rough=mix(rough,.55+.23*chips,.72*(1.-tire));
			ao = arm.r*(1.-.28*crack);
		} else {
			vec3 stone = texture(slab_diff,uv).rgb;
			arm = texture(slab_arm,uv).rgb;
			n = texture(slab_nor_gl,uv).rgb;
			vec3 variation = mix(vec3(.76,.79,.82),vec3(.91,.74,.605),step(2.,tile.x));
			if(tile.y>=2.) variation *= tile.x<2. ? vec3(.58,.66,.63) : vec3(.63,.73,.79);
			base = stone*variation*(.81+.47*aerial.b);
			// Saw cuts at the kerb, accumulated dirt in the scanned joints.
			float border = 1.-smoothstep(7.,8.76,lane);
			float span = max(side.x,side.y);
			float seam = abs(fract((span-11.6)/1.6+.5)-.5)*1.6;
			float cut = border*(1.-smoothstep(.004,.018+fwidth(span),seam));
			cut *= smoothstep(11.52,11.65,span)*(1.-smoothstep(12.,28.,d));
			float dirt = (1.-arm.r)*(.23+.47*border+.27*foot);
			shadow *= 1.-.52*detail*furniture_contact(p,side,tile);
			base *= 1.-min(.61,dirt+.39*cut);
			float channel = 1.-aerial.a+.28*(1.-arm.r)+.074*foot+.066*border;
			pond = smoothstep(.649,.77,channel+.162*level)*smoothstep(.07,.48,water);
			ao = max(.58,arm.r);
			float edge_pool = border*water*(1.-smoothstep(.1,.87,abs(lane-7.36)));
			pond = max(pond,edge_pool*smoothstep(.46,.81,channel));
			rough = mix(clamp(arm.g,.71,.9),.406+.137*arm.g,water);
		}
		base *= shadow*(1.-.41*water-.135*pond);
		ao *= shadow;
		float rain = world_film.x*exposure;
		rough = mix(rough,.061+.033*arm.g+.032*rain,pond);
		amplitude *= 1.-.28*water;
		// Smooth the aggregate directly; the expanding ring disturbs both
		// the material normal and the matching parcel reflection below.
		n.xy = mix(n.xy,vec2(.5),.916*pond);
		float footprint = length(fwidth(world.xz));
		if(pond*rain>.015 && d<21.) {
			float attenuation = 1.-smoothstep(.018,.077,footprint);
			vec2 ring = impact(world.xz*2.39,TIME*1.84);
			n.xy += ring*vec2(.22,-.22)*rain*pond*attenuation*(1.-smoothstep(15.,21.,d));
		}
		// Fold the eight real cantilevers onto a quadrant. The diffuse term
		// also reaches the dry pavement and never follows the eye.
		vec2 delta = sign(p)*(vec2(6.64,side.y<29. ? 19. : 39.)-side);
		float pool = max(0.,1.-dot(delta,delta)/91.);
		float arcade = (1.-smoothstep(.0,4.6,abs(edge)))*step(.1,dims.z);
		// Only the inward-facing sides receive light from the retail bays.
		bool along_x = shade_edge.y>shade_edge.x;
		float front = along_x ? side.y : side.x;
		float across = along_x ? side.x : side.y;
		float half_span = max(.5,along_x ? dims.x : dims.y);
		float bays = tile.y<2. ? (tile.x<2. ? 8. : 6.) : (tile.x<2. ? 10. : 9.);
		float pane = (across-29.+half_span)*.5*bays/half_span;
		float opening = smoothstep(.0,.23,min(fract(pane),1.-fract(pane)));
		float spill_light = (1.-step(29.,front))*(.36+.64*opening);
		arcade *= .58+spill_light*(1.-smoothstep(.0,3.4,abs(edge)))*1.45;
		glow = night*ao*base*(vec3(1.,.576,.244)*pool*pool*1.46+
			vec3(.74,.379,.174)*arcade*arcade)*detail;
		if(water>.05 && d<56.) {
			vec3 eye = normalize(CAMERA_POSITION_WORLD-(world+vec3(8000.,0.,0.)));
			vec2 slope = (n.xy-.5)*vec2(1.,-1.)*amplitude;
			vec3 r = reflect(-eye,normalize(vec3(slope.x,1.,slope.y)));
			float fresnel = .047+.67*pow(1.-clamp(eye.y,0.,1.),4.);
			float clarity = (1.-smoothstep(.09,.59,rough))*(.26+.74*pond);
			vec3 image = vec3(0.);
			if (pond>.08) image = image_in_film(r,tile,p,1.-clarity*.68)*fresnel*smoothstep(.08,.36,pond);
			image += vec3(.78,.43,.19)*spill(delta,eye,slope,rough)*night;
			glow += image*water*clarity*(1.-smoothstep(33.,56.,d))*ao;
		}
	} else if(!joinery && kind==5.) {
		glow = vec3(2.34,1.13,.398)*night;
		rough = .22;
	} else if((!joinery && kind==4.) || (joinery && kind==0.)) {
		vec2 st = vec2(metres.x,-metres.y)/2.1023;
		vec3 cement = texture(masonry_diff,st).rgb;
		vec3 arm = texture(masonry_arm,st).rgb;
		float splatter = 1.-smoothstep(.06,.57,world.y+.42*(aerial.a-.54));
		float runoff = texture(macro_asphalt,st*vec2(.13,.014)).b;
		float soak = moisture*clamp(.38+splatter+.62*runoff,0.,1.);
		base = mix(paint,cement,.77)*(.94-.38*soak-.39*splatter);
		rough = mix(clamp(arm.g,.7,.89),.436+.123*arm.g,soak);
		n = texture(masonry_nor_gl,st).rgb;
		n.y = 1.-n.y;
		ao = arm.r*(1.-.48*splatter);
	} else {
		metal = (deck || (!joinery && kind==3.)) ? .78 : .04;
		rough = .43-.127*moisture+.14*(aerial.b-.5);
		base *= .79+.46*aerial.b;
	}
	ALBEDO = base;
	SPECULAR = ground ? mix(.46,.255,moisture) : .46;
	EMISSION = glow;
	METALLIC = metal;
	ROUGHNESS = rough;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = amplitude*detail;
	AO = ao;
}
