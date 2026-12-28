// Morozov roads. Scalar controls are snow retained after ploughing,
// truck traffic, iron-rich grime and salt. Boundaries follow Districts.region.
// Blend the service regimes over 60 m to avoid a seam bisecting a crossroads.
#include "res://native/morozov_press.gdshaderinc"
uniform sampler2D winter_mix : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D winter_mix_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D winter_mix_arm : repeat_enable, filter_linear_mipmap;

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
vec2 wheel_contact(vec2 cross_m, float axle, float lane, float trucks) {
	vec2 offset = abs(abs(cross_m-vec2(lane))-vec2(axle));
	vec2 groove = 1.-smoothstep(vec2(.086),vec2(.25+.09*trucks),offset);
	vec2 rut = 1.-smoothstep(vec2(.24),vec2(.68),offset);
	return vec2(max(groove.x,groove.y),max(rut.x,rut.y));
}

void road_frost(vec2 pos, vec2 uv_m, float detail, float grain, float damp,
		inout vec3 albedo, inout float rough, inout vec3 normal_map,
		inout float strength, inout float ao) {
	vec2 road = abs(mod(pos+50.,100.)-50.);
	bool yard = abs(pos.x)<5.1 && abs(pos.y)<21.;
	if (yard) road.y = 50.;
	vec4 zone = service_area(pos);
	float edge = min(road.x,road.y)/(yard ? 5. : 7.);
	float storm = smoothstep(.54,.94,frost);
	vec2 salt_uv = uv_m*.5;
	vec3 crust = texture(winter_mix,salt_uv).rgb;
	vec2 arm = texture(winter_mix_arm,salt_uv).rg;
	vec3 snow_normal = texture(winter_mix_n,salt_uv).rgb;
	// The scan stays isotropic at two metres. Only the much larger
	// distribution of snow uses the wind-swept height field.
	float drift = texture(snow,uv_m*.047).r;
	float grit = clamp(2.9*(crust.g-.15),-.36,.64);
	float scatter = (drift-.68)*.74+.25*grit;
	float lane = yard ? 2.26 : 3.38;
	float axle = .84+.15*zone.y;
	vec2 block = mod(pos+50.,100.)-50.;
	vec2 sign_lane = sign(block);
	vec2 center = vec2(lane)+.105*sin(pos.yx*.153+sign_lane*1.72)+.035*sin(pos.yx*.47);
	vec2 wheels = wheel_contact(road-center,axle,0.,zone.y);
	float pile = smoothstep(.64,1.04,edge+scatter*.38);
	float packed = smoothstep(.11,.75,zone.x*.62+pile*.55+scatter+.32*storm+.13);
	float clear = (.63*wheels.x+.24*wheels.y)*(1.-.37*storm);
	float cover = packed*(1.-clear);
	float mud = zone.z*(.18+.82*pile)*(.94-.46*storm);
	float salt = zone.w*smoothstep(.15,.47,packed)*(1.-smoothstep(.51,.83,packed));
	float glaze = smoothstep(.19,.87,.36*damp+.48*wheels.x+.34*wheels.y+.14*zone.w-.29*grit);
	glaze *= (1.-.78*cover)*(1.-.47*storm);
	vec3 slush = mix(crust*vec3(1.19,1.23,1.28),vec3(.64,.72,.79)*drift,
		smoothstep(.6,1.,cover)*(.63+.31*storm));
	vec3 colour = mix(albedo,slush,cover);
	colour *= mix(vec3(1.),vec3(.85,.57,.39),mud);
	colour += salt*max(.0,grain-.6)*vec3(.17,.153,.12);
	// Specular response comes from the scene's actual sky and lights.
	// Compacted ice fills pores, darkens the substrate and smooths normals.
	albedo = mix(albedo,colour*(1.-.24*glaze),detail);
	rough = mix(rough,mix(mix(rough,arm.g,cover),.175,glaze),detail);
	normal_map = mix(normal_map,snow_normal,cover);
	strength *= (1.-.60*glaze)*(1.-.19*cover);
	ao = mix(1.,arm.r,cover);
	float footprint = max(length(dFdx(uv_m)),length(dFdy(uv_m)));
	float visible = 1.-smoothstep(.013,.054,footprint);
	if (visible>.01 && wheels.x>.01) {
		vec2 d = abs(road-center)-axle;
		bool lateral = abs(d.y)<abs(d.x);
		float delta = lateral ? d.y : d.x;
		float travel = lateral ? pos.x : -pos.y;
		float flip = lateral ? -sign(block.y)*(sign(road.y-center.y)) : sign(block.x)*sign(road.x-center.x);
		float phase = (lateral ? sign_lane.y : sign_lane.x)*.117;
		if (abs(delta)<.199) {
			vec4 mark = press_stamp(vec2(delta,travel+phase),vec2(step(.56,zone.y),0.),footprint);
			mark.x *= flip;
			if (lateral) mark.xy = mark.yx;
			press_snow(mark,visible*(.31+.63*packed)*(1.-.32*storm),albedo,rough,normal_map,ao);
		}
	}
}
