// Morozov roads. Scalar controls are snow retained after ploughing,
// truck traffic, iron-rich grime and salt. Boundaries follow Districts.region.
// Blend the service regimes over 60 m to avoid a seam bisecting a crossroads.
#include "res://native/morozov_walk.gdshaderinc"

#include "res://native/severnaya/plough.gdshaderinc"

vec4 service_area(vec2 xz) {
	vec3 cut = smoothstep(vec3(-1030.,970.,2970.),vec3(-970.,1030.,3030.),vec3(xz.x));
	vec4 a = mix(vec4(.23,.48,.23,.84),vec4(.48,.12,.10,.41),cut.x); // station / north
	vec4 b = mix(vec4(.26,.92,.93,.32),vec4(.53,.79,.37,.74),cut.z); // foundry / port
	vec4 c = mix(vec4(.62,.05,.04,.26),vec4(.28,.25,.14,.88),cut.x); // campus / TV
	vec4 d = mix(vec4(.36,.98,.70,.55),vec4(.09,.43,.08,.94),cut.z); // CHP / airfield
	return mix(mix(a,b,cut.y),mix(c,d,cut.y),smoothstep(1970.,2030.,xz.y));
}

// Wheel paths are 1.68 to 1.98 m apart. At crossings both directions
// compress the snow instead of switching diagonally half way across.
vec2 wheel_contact(vec2 cross_m, float axle, float trucks) {
	vec2 offset = abs(abs(cross_m)-vec2(axle));
	vec2 groove = 1.-smoothstep(vec2(.086),vec2(.25+.09*trucks),offset);
	vec2 rut = 1.-smoothstep(vec2(.24),vec2(.68),offset);
	return vec2(max(groove.x,groove.y),max(rut.x,rut.y));
}

// 30 m aerial capture with a separate 3 m aggregate and 2 m slush layer.
// R/G tangent normal, B diffuse luminance with AO, A height with roughness.
uniform sampler2D aggregate_scan : filter_linear_mipmap, repeat_enable;
// Packed linear data. R is sRGB luminance, G is height. BA come from
// a separate impression scan. Rotate the latter with the traffic axis.
uniform sampler2D winter : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D winter_surface : filter_linear_mipmap_anisotropic, repeat_enable;

void road_frost(vec2 pos, vec2 uv_m, float detail, float grain, float damp,
		inout vec3 albedo, inout float rough, inout vec3 normal_map,
		inout float strength, inout float ao) {
	vec2 road = abs(mod(pos+50.,100.)-50.);
	bool yard = abs(pos.x)<5.1 && abs(pos.y)<21.;
	if (yard) road.y = 50.;
	vec4 zone = service_area(pos);
	// Follow the grader out of the 10 m throat onto the 14 m street.
	float throat = (1.-smoothstep(21.,30.,abs(pos.y)))*(1.-smoothstep(5.,7.,abs(pos.x)));
	float edge = min(road.x,road.y)/(7.-2.*throat);
	float storm = smoothstep(.54,.94,trapped_snow(frost));
	float footprint = max(length(dFdx(uv_m)),length(dFdy(uv_m)));
	vec4 salt_ch;
	vec4 salt_xyar;
	ground_plate(uv_m,vec2(0.),2.,footprint,salt_ch,salt_xyar);
	vec3 crust = salt_ch.rgb;
	vec2 arm = salt_xyar.ba;
	vec3 snow_normal = vec3(salt_xyar.rg,1.);
	// The scan stays isotropic at two metres. Only the much larger
	// distribution of snow uses the wind-swept height field.
	vec4 scan = texture(aggregate_scan,(uv_m+vec2(1.7,5.38))/30.);
	float cut = (1.-smoothstep(.198,.35,scan.b))*(1.-smoothstep(.44,.81,scan.a));
	float pitch = smoothstep(.43,.77,scan.a);
	albedo *= mix(1.,clamp((scan.b-.11)*3.58,.33,1.57),detail);
	normal_map.xy = clamp(normal_map.xy+(scan.xy-.533)*.88*detail,vec2(.01),vec2(.99));
	// Use the paired AO/roughness plate at exactly the road's 3 m scale.
	// Reuse the photographed crack exposure and pore relief from this scan.
	// Leave weather masks, ruts and the later imprint samples untouched.
	vec2 pores = texture(yard_orm,uv_m/3.).rg;
	float stone_grain = (pores.r-.86)*.69+(pores.g-.74)*.35;
	albedo *= 1.+detail*clamp(stone_grain,-.34,.18);
	normal_map.xy = clamp(.5+(normal_map.xy-.5)*(1.+.24*detail),vec2(.01),vec2(.99));
	float drift = texture(snow,uv_m*.047).r;
	float grit = clamp(2.9*(crust.g-.15),-.36,.64);
	float scatter = (drift-.68)*.74+.25*grit+.58*(salt_ch.a-.60);
	float lane = mix(3.38,2.26,throat);
	float axle = .84+.15*zone.y;
	vec2 block = mod(pos+50.,100.)-50.;
	vec2 sign_lane = sign(block);
	vec2 center = vec2(lane)+.105*sin(pos.yx*.153+sign_lane*1.72)+.035*sin(pos.yx*.47);
	// Independent steering on the two carriageways. Lane drift remains
	// periodic across tile boundaries and does not move the central lane.
	vec2 phase_m = pos.yx + sign_lane*vec2(31.7,17.3);
	vec2 wander = .21*sin(phase_m*.057)+.119*sin(phase_m*.212+.8*sign_lane);
	center += wander*(.71+.43*zone.y);
	vec2 wheels = wheel_contact(road-center,axle,zone.y);
	vec2 old_line = center-.31*sign_lane+.17*sin(phase_m*.092);
	vec2 older = wheel_contact(road-old_line,.817,zone.y);
	float pile = smoothstep(.58,1.01,edge+scatter*.32);
	// Long scuff marks are advected down the road, using the scan height
	// again in tyre space. Keep the original aggregate isotropic.
	vec2 traffic = road.x<road.y ? pos : pos.yx;
	vec2 tread_uv = (16.+fract(traffic*vec2(.64,.097))*736.)/1536.;
	float slop = textureLod(ground_ch,tread_uv,clamp(log2(max(1.,footprint*338.)),0.,4.)).a;
	scatter += .83*(slop-.54)*(.34+.66*wheels.y);
	// Low-frequency drainage from the same scanned relief as the snow,
	// independently oriented. The fine height field breaks up its banks.
	vec2 watershed = mat2(vec2(.8,.6),vec2(-.6,.8))*uv_m;
	vec2 tile = (16.+fract(watershed/11.7)*736.)/1536.;
	float basin = textureLod(ground_ch,tile,clamp(log2(max(1.,footprint*63.)),0.,4.)).a;
	// The two-metre threshold blends back into the road batch at the
	// boundary. Only pixels inside that threshold calculate both finishes.
	vec2 ice_uv = uv_m*.5;
	vec4 grit_scan = texture(winter,ice_uv);
	vec4 grains = texture(winter_surface,ice_uv);
	vec2 wheel_uv = (road.x<road.y ? uv_m : uv_m.yx)/2.25;
	// Fade between vehicle directions at crossroads, where the city
	// already lays down two independent sets of stamped prints.
	vec2 imprint = textureLod(winter,wheel_uv,clamp(log2(max(1.,footprint*455.)),0.,7.)).ba;
	// A direction switch at the crossing used to split slush and
	// specular puddles diagonally. Resolve to the continuous basin there.
	float direction = smoothstep(.05,.78,abs(road.x-road.y));
	slop = mix(basin,slop,direction);
	float churn = (imprint.x-.265)*1.67+(imprint.y-.75)*.51;
	churn *= direction;
	float chips = (grit_scan.g-.60)*1.6+(grit_scan.r-.46)*.83;
	float fracture = chips+.51*churn+.24*(basin-.56);
	float salt_luma = pow(grit_scan.r,2.2);
	vec3 frost_chip = vec3(.92,.96,1.)*salt_luma*grains.b;
	float yard_weight = (1.-smoothstep(18.8,21.,abs(pos.y)))*(1.-smoothstep(4.84,5.,abs(pos.x)));
	vec3 approach = albedo;
	float response = rough;
	vec3 slope = normal_map;
	float depth = strength;
	float shade = ao;
	if (yard_weight>0.) {
		ploughed_lane(pos,uv_m,detail,scan,salt_ch,salt_xyar,storm,basin,slop,drift,fracture,frost_chip,grains,
			approach,response,slope,depth,shade);
		if (yard_weight>=1.) {
			albedo = approach;
			rough = response;
			normal_map = slope;
			strength = depth;
			ao = shade;
			return;
		}
	}
	float broken = .53*fracture+.69*(basin-.60)+.32*(grain-.62);
	float packed = smoothstep(.18,.75,zone.x*.59+pile*.65+scatter+broken+.38*storm+.13);
	float prior = smoothstep(.28,.69,basin+.42*(slop-.52));
	float clear = max(.47*wheels.x+.47*wheels.y,prior*.46*older.x)*(1.-.37*storm);
	// Graders push a ridge to the kerb. In ploughed lanes the high
	// aggregate is bare first, while salt remains in the indentations.
	float ridges = smoothstep(.71,.93,edge+broken*.45+scatter*.33);
	float relief = .26*fracture+.56*(salt_ch.a-basin)+.29*(.64-grain);
	// Warm tyres sweep loose snow into long granular shoulders. In the
	// open lane the slush is translucent and the underlying scan still shows.
	float track = clamp(.45*wheels.x+.7*wheels.y,0.,1.);
	float shoulder = smoothstep(.72,.94,edge);
	// Crushed snow reveals the dark substrate at the wheel contact.
	// Adjacent windrows trap grit according to the actual salt scan.
	float compression = wheels.x*direction*(1.-.73*storm)*smoothstep(.18,.69,.46+.68*broken);
	float tailings = shoulder*(1.-storm*.74)*smoothstep(.29,.84,.35*basin+.83*salt_ch.a);
	float cover = max(ridges*.97,smoothstep(.16,.88,packed+relief))*(1.-clear);
	cover *= mix(.33+.21*slop,1.,max(shoulder,storm));
	cover = max(cover*(1.-.37*compression),shoulder*(.72+.25*salt_ch.a));
	vec2 swath = traffic*vec2(.31,.051);
	vec4 sweep = texture(aggregate_scan,swath);
	if (road.x>=road.y) sweep.xy = sweep.yx;
	sweep.y = 1.-sweep.y; // world +Z runs opposite the paving V axis
	sweep = mix(scan,sweep,direction);
	float slurry = smoothstep(.38,.83,sweep.a+.19*broken);
	float runnel = (1.-smoothstep(.36,.72,sweep.a-.21*track))*(1.-cover);
	float mud = (.12+.75*zone.z)*(.17+.83*pile)*(.94-.46*storm);
	float hollow = .58-basin+.4*(.54-salt_ch.a)+.09*damp+.08*wheels.y-.085*grain;
	hollow += .27*(.52-pitch)+.12*cut;
	float film = smoothstep(.063,.166,hollow+.37*(.55-basin)+.29*(.51-slop))*(1.-smoothstep(.44,.91,cover))*(1.-.9*storm);
	film = max(film,runnel*(.89-.79*storm));
	// The compacted bank sits *beside* the tread. Broken meltwater
	// gathers underneath it, exposing larger aggregate on the centreline.
	float berm = max(0.,wheels.y-wheels.x)*smoothstep(.32,.74,slop+.33*broken);
	float thaw = berm*(1.-.84*storm);
	float cracks = cut*smoothstep(.28,.72,basin+.25*salt_ch.a);
	film = max(film,(1.-cover)*(.57*thaw+.36*cracks));
	float salt = zone.w*smoothstep(.15,.47,packed)*(1.-smoothstep(.51,.83,packed));
	float glaze = smoothstep(.19,.87,.36*damp+.48*wheels.x+.34*wheels.y+.14*zone.w-.29*grit);
	glaze *= (1.-.78*cover)*(1.-.47*storm);
	glaze = max(glaze*.92,film);
	glaze = max(glaze,track*.89*(1.-storm)*(1.-cover));
	glaze *= 1.-.25*smoothstep(.47,.73,slop+.21*(grain-.54));
	vec3 slush = mix(crust*vec3(1.19,1.23,1.28),vec3(.64,.72,.79)*drift,
		smoothstep(.6,1.,cover)*(.63+.31*storm));
	vec3 colour = mix(albedo*vec3(.81,.78,.73),slush,cover);
	float scoured = (.53*wheels.y+.47*wheels.x)*(1.-cover)*(1.-.82*storm);
	colour *= (1.-.34*film)*(1.-.58*scoured);
	// Abraded asphalt shows loose crystals on high aggregate. Depressions
	// retain slush and reveal irregular compacted ruts through the salt.
	float crystals = smoothstep(-.08,.38,fracture+.15*packed-.26*track);
	float shear = smoothstep(-.19,.24,-churn+.32*track-.05);
	float dusting = (.17+.56*crystals)*(1.-cover)*(1.-.81*glaze);
	colour = mix(colour,frost_chip,dusting);
	colour *= 1.-.29*shear*track*(1.-storm);
	float bare = (1.-cover)*(1.-.76*storm);
	// Exposed cracks cut through churned snow even in the wet lane.
	float split = 1.-smoothstep(.292,.362,scan.b+.093*(scan.a-.61));
	colour *= 1.-.47*split*bare;
	colour += (.088*max(0.,grain-.48)+.034*slurry)*vec3(.92,.93,.98)*bare*(1.-track);
	colour *= mix(vec3(1.),vec3(.69,.73,.8)*(.65+.55*slurry),bare);
	colour += vec3(.073,.079,.087)*bare*slurry*(1.-track)*smoothstep(.43,.72,slop);
	colour *= mix(.81,1.13,cover);
	colour *= 1.-.58*cut*(1.-cover);
	colour += vec3(.15,.154,.16)*cut*cover;
	ao *= 1.-.22*ridges*(1.-arm.r);
	colour *= 1.-vec3(.14,.21,.26)*pile*zone.w;
	colour *= mix(vec3(1.),vec3(.85,.57,.39),mud);
	colour *= vec3(1.)-tailings*vec3(.23,.28,.33)-.12*compression;
	ao *= 1.-.21*tailings;
	colour = mix(colour,crust*vec3(.49,.425,.353),thaw*.31);
	colour *= 1.-.24*cracks*(1.-cover);
	colour += salt*max(.0,grain-.6)*vec3(.17,.153,.12);
	// Specular response comes from the scene's actual sky and lights.
	// Compacted ice fills pores, darkens the substrate and smooths normals.
	albedo = mix(albedo,colour*(1.-.24*glaze),detail);
	// Only the depressions form continuous films. Wet rubber on a
	// raised patch still scatters the sun over its rough aggregate.
	float broken_surface = mix(.46+.26*grain,max(.73,arm.g),cover);
	float water = mix(.26,winter_night ? .067 : .092,film);
	rough = mix(max(.52,rough),mix(broken_surface,water,glaze),detail);
	rough = mix(rough,grains.a,dusting*detail);
	normal_map.xy = mix(normal_map.xy,grains.xy,dusting);
	normal_map = mix(normal_map,snow_normal,cover);
	normal_map.xy = mix(normal_map.xy,sweep.xy,thaw*.28);
	normal_map.xy = mix(normal_map.xy,vec2(.5),film*detail*.74);
	rough = mix(rough,water,smoothstep(.56,.92,film)*detail);
	strength *= (1.-.39*glaze-.32*film)*(1.-.19*cover);
	ao = mix(mix(1.,pores.r,.56*detail),arm.r,cover)*(1.-.18*pile);
	float visible = 1.-smoothstep(.013,.054,footprint);
	if (visible>.01 && max(wheels.x,older.x)>.01) {
		vec2 d = abs(road-center)-axle;
		bool lateral = abs(d.y)<abs(d.x);
		float delta = lateral ? d.y : d.x;
		float travel = lateral ? pos.x : -pos.y;
		float flip = lateral ? -sign(block.y)*(sign(road.y-center.y)) : sign(block.x)*sign(road.x-center.x);
		float phase = (lateral ? sign_lane.y : sign_lane.x)*.117;
		float obscured = smoothstep(.23,.67,slop-.21*broken);
		vec2 trail = abs(road-old_line)-.817;
		bool crossing = abs(trail.y)<abs(trail.x);
		float offset = crossing ? trail.y : trail.x;
		if (abs(offset)<.189 && prior>.14 && abs(delta)>.144) {
			vec4 print_b = press_stamp(vec2(offset,(crossing ? pos.x : -pos.y)+.239),vec2(0.),footprint);
			print_b.x *= crossing ? -sign(block.y)*sign(road.y-old_line.y) : sign(block.x)*sign(road.x-old_line.x);
			if (crossing) print_b.xy = print_b.yx;
			press_snow(print_b,visible*prior*.44*(1.-.8*storm),albedo,rough,normal_map,ao);
		}
		if (abs(delta)<.199) {
			vec4 mark = press_stamp(vec2(delta,travel+phase),vec2(step(.56,zone.y),0.),footprint);
			mark.x *= flip;
			if (lateral) mark.xy = mark.yx;
			press_snow(mark,visible*(.39+.56*packed)*(.65+.35*obscured)*(1.-.32*storm),albedo,rough,normal_map,ao);
		}
	}
	if (yard_weight>0.) {
		albedo = mix(albedo,approach,yard_weight);
		rough = mix(rough,response,yard_weight);
		normal_map = mix(normal_map,slope,yard_weight);
		strength = mix(strength,depth,yard_weight);
		ao = mix(ao,shade,yard_weight);
	}
}

// Sky occlusion at the five non-moving starter cars. Match the two axles,
// the 4.41 m body and the actual alternating curb poses in ParkedCars.
// This attenuates diffuse and ambient light, never draws a floating quad.
float parked_occlusion(vec2 pos) {
	float index = clamp(round(pos.y*.125),-2.,2.);
	float side = 2.*mod(index,2.)-1.;
	vec2 p = vec2(pos.x-3.*side,(index*8.-pos.y)*side)/.88;
	vec2 wheel = vec2(abs(p.x)-.83,min(abs(p.y+1.35),abs(p.y-1.28)));
	vec2 box = abs(p)-vec2(.77,1.84);
	float hull = 1.-smoothstep(-.16,.58,length(max(box,vec2(0.)))+min(max(box.x,box.y),0.));
	return max(.77*hull,.95*(1.-smoothstep(.07,.29,length(wheel))));
}

// A finite street canyon for the reflection on smooth water films. Intersect
// a reflected ray with the closest facade plane. Never repeat the lamp grid
// in screen space. The same distant town panorama is used by the windows.
uniform sampler2D ice_town : source_color, filter_linear_mipmap, repeat_enable;
vec3 ice_image(vec3 ray, vec2 plan, float dark, float roughness, float distance_m) {
	vec2 block = mod(plan+50.,100.)-50.;
	vec2 ray_xz = ray.xz;
	vec2 hit = (18.-sign(ray_xz)*block)/max(abs(ray_xz),vec2(.001));
	vec2 along = abs(block.yx+hit*ray_xz.yx);
	vec2 wall = smoothstep(vec2(14.),vec2(19.),along)*(1.-smoothstep(vec2(38.),vec2(45.),along));
	vec2 height = hit*max(0.,ray.y);
	wall *= (1.-smoothstep(vec2(8.),vec2(21.),height))*step(vec2(0.),height);
	float cover = max(wall.x,wall.y);
	vec2 uv = vec2(atan(ray.z,ray.x)*.15915494+.5,.25+dark*.5-.15*min(.9,ray.y));
	vec3 town = textureLod(ice_town,uv,clamp(roughness*8.+distance_m*.052,1.,5.)).rgb;
	town = mix(town,vec3(dot(town,vec3(.28,.60,.12))),.36+.52*dark);
	// In the short courtyard a ray meets either the real stair
	// enclosure or the low wings, well before the outer block.
	if (abs(plan.x)<5.1 && abs(plan.y)<21.) {
		float travel = (7.85-plan.y)/min(-.001,ray.z);
		float u = abs(plan.x+travel*ray.x);
		float h = travel*ray.y;
		float frame = (1.-smoothstep(2.16,2.77,u))*step(.0,travel)*step(ray.z,-.01);
		float aperture = (1.-smoothstep(1.48,2.16,h))*frame;
		float court = smoothstep(2.24,4.55,u)*(1.-smoothstep(6.,9.,h));
		cover = max(cover,.46+.54*court);
		town = mix(town,vec3(.087,.176,.196),frame*.64);
		town *= 1.-.87*aperture;
		// Opaque vehicles also occlude the reflected sky.
		town *= .98-.72*parked_occlusion(plan+ray.xz*.59);
	}
	return town*cover*mix(vec3(.43,.49,.61),vec3(.44,.40,.36),dark);
}

// Actual downlight centres and fade weights in this tile stream. A rough
// plane sees a long, narrow image at grazing incidence. Resolve in the
// eye's horizontal basis to avoid a divide by the ray's elevation.
uniform vec4 socket_a = vec4(0.);
uniform vec4 socket_b = vec4(0.);
float socket_image(vec4 lamp, vec3 point_m, vec3 to_eye, float range_m, vec2 slope, float roughness) {
	if (lamp.w<=.001) return 0.;
	vec3 source = lamp.xyz-point_m;
	float aperture = 1.-smoothstep(6.5,9.3,length(source.xz));
	vec3 half_ray = normalize(normalize(source)+to_eye);
	vec2 forward = to_eye.xz/max(.001,length(to_eye.xz));
	vec2 error = half_ray.xz-slope;
	vec2 width = vec2(.067,.184)+vec2(.20,.45)*roughness*roughness;
	vec2 d = vec2(dot(error,vec2(forward.y,-forward.x)),dot(error,forward))/width;
	float den = 1.+dot(d,d);
	return lamp.w*aperture*smoothstep(.6,1.6,range_m)*(.72/(den*den)+.28/den);
}
