// Both passes receive identical transforms and plan IDs in the otherwise
// unused instance colour alpha. No extra MultiMesh stream or readback.
uniform bool night = false;
uniform vec3 horizon : source_color = vec3(.89,.65,.45);
uniform vec3 zenith : source_color = vec3(.09,.25,.42);
varying vec2 bay;
varying flat float plan;
varying flat float lot;
varying flat vec3 outward;
varying flat vec2 span;
varying flat vec2 opening;
varying flat float facing_id;
varying vec3 world;

float family_hash(vec3 key) {
	vec3 s = fract(key * vec3(.1031,.11369,.13787));
	s += dot(s,s.yxz + 19.19);
	return fract((s.x + s.y) * s.z);
}

varying vec2 metres;
void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	mat4 model = MODEL_MATRIX;
	float code = COLOR.a;
	vec3 origin = model[3].xyz - vec3(12000.,0.,0.);
	vec3 size = vec3(length(model[0].xyz),length(model[1].xyz),length(model[2].xyz));
	world = origin + p*size;
	outward = n;
	plan = clamp(round(8.*code)-1.,0.,5.);
	vec3 across = abs(n.y)>.5 ? vec3(1.,0.,0.) : cross(vec3(0.,1.,0.),n);
	// Different structural rhythms, all on the existing 3.15 m storeys.
	float pitch = plan==0. ? 2.6 : plan==1. ? 2. : plan==2. ? 3.25 :
		plan==3. ? 2.36 : plan==4. ? 2.89 : 2.17;
	TANGENT = across;
	BINORMAL = cross(n,across);
	metres = vec2(dot(world,TANGENT),-dot(world,BINORMAL));
	float width = length(size*across);
	float count = max(1.,round(width/pitch));
	span = vec2(width/count,3.15);
	bay = vec2((dot(p,across)+.5)*count,(world.y+.09)/3.15);
	opening = plan==0. ? vec2(.347,.325) : plan==1. ? vec2(.432,.406) :
		plan==2. ? vec2(.379,.32) : plan==3. ? vec2(.302,.348) :
		plan==4. ? vec2(.37,.297) : vec2(.405,.35);
	// All setbacks share their parent lot's material tone and room grouping.
	vec2 lot_id = floor(origin.xz / 50.);
	lot = family_hash(vec3(lot_id,plan+2.));
	facing_id = 19.*lot + 2.4*n.z - 4.2*n.x;
	// Canal shophouses, garden screens and shipyard glazing have
	// separate aspect ratios on the same storey grid at every distance.
	if (origin.z>=150.) {
		opening = vec2(plan==2. ? .421 : .379,.192+.071*step(.48,lot));
	} else if (origin.z<=-150.) {
		opening *= vec2(.79+.138*step(.47,lot),.96);
	} else if (abs(n.x)>.5 && plan!=1.) {
		opening.x *= .81;
	}
	if(size.x<2.) opening = vec2(0.);
}

vec2 residents(vec2 cell, float face) {
	float group = family_hash(vec3(floor(cell.x*.5),cell.y,face));
	float single = family_hash(vec3(cell,face+3.1));
	float lit = smoothstep(.55,.64,.73*group+.27*single);
	return vec2(lit,single);
}

vec3 lamp_tint(float id) {
	return mix(vec3(1.,.574,.285),vec3(.6,.82,1.),smoothstep(.68,.85,id));
}

vec3 district_colour(float type, float seed) {
	vec3 c = type==0. ? vec3(.49,.44,.343) : type==1. ? vec3(.14,.246,.226) :
		type==2. ? vec3(.156,.162,.156) : type==3. ? vec3(.34,.131,.073) :
		type==4. ? vec3(.615,.58,.489) : vec3(.305,.303,.273);
	return c * mix(vec3(.75,.8,.84),vec3(1.09,1.045,.986),seed);
}
