shader_type spatial;
uniform sampler2D wall : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_arm : filter_linear_mipmap, repeat_enable;
uniform float plate_m = 1.;
uniform float echo_radius = -1.0;
uniform bool reverse_echo = false;
uniform bool after_dark = false;
uniform vec3 horizon : source_color = vec3(0.996, 0.467, 0.494);
uniform vec3 zenith : source_color = vec3(0.251, 0.404, 0.518);
uniform bool brick = false;
uniform float frost = 0.;
uniform bool canal_city = false;
varying vec2 metres;
varying vec3 world;
varying vec3 facing;
varying vec4 tint;
varying vec2 bays;
varying flat float frontage;
varying flat float plane;
#include "morozov_facades/shell.gdshaderinc"
void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	plane = abs(NORMAL.x)>.5 ? world.x : world.z;
	facing = normalize(mat3(MODEL_MATRIX)*NORMAL);
	tint = COLOR;
	vec3 axis = abs(NORMAL.y) > .5 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = cross(axis,NORMAL);
	BINORMAL = axis;
	metres = vec2(dot(world,TANGENT),dot(world,axis));
	// Keep bays centred on each wall, including facades facing negative X/Z.
	// The first three floors share this grid with the physical outer frames.
	frontage = length(mat3(MODEL_MATRIX)*TANGENT);
	float count = world.x>6500. ? 12. : 6.;
	if(frontage<14.5) count = max(2.,round(frontage/1.7));
	bays = vec2((dot(VERTEX,TANGENT)+.5)*count,(world.y+.09)/3.15);
	if (world.x<=6500.) {
		vec4 params;
		vec4 dims;
		vec2 local_m;
		winter_vertex(MODEL_MATRIX,VERTEX,NORMAL,TANGENT,COLOR,params,dims,local_m);
		parcel = params;
		dimensions = dims;
		run_m = local_m;
	}
}
// Project the sight line through a recessed window onto the first wall,
// floor or ceiling of a 1.6 x 3.15 m bay. No extra geometry or screen reads.
vec3 office(vec2 uv, vec3 sight, vec3 face, float seed) {
	vec2 slope = vec2(dot(cross(vec3(0.,1.,0.),face),sight),sight.y);
	slope /= vec2(frontage/12.,3.15) * max(.035,abs(dot(sight,face)));
	vec2 boundary = mix(uv,1.0-uv,step(vec2(0.),slope));
	vec2 dist = boundary / max(abs(slope),vec2(.0001));
	float depth = 2.6 + seed*1.3;
	float advance = min(depth,min(dist.x,dist.y));
	vec2 hit = uv + advance*slope;
	float ceiling = step(dist.y,min(depth,dist.x))*step(.99,hit.y);
	float sidewall = step(dist.x,min(depth,dist.y));
	float back = step(depth,min(dist.x,dist.y));
	float strip = 1.-smoothstep(.065,.105,abs(hit.x-.5));
	float cabinet = back*step(hit.y,.40)*step(abs(hit.x-.47),.34);
	float partition = sidewall*step(.48,fract(advance*.85))*step(hit.y,.65);
	float curtain = step(uv.x,.04+.32*fract(seed*13.));
	float cloth = .36+.09*cos(uv.x*60.);
	float value = .28+.21*sidewall+.46*back+.42*ceiling;
	value += .95*ceiling*strip*step(.6,advance)*step(advance,2.35);
	value *= 1.-.71*cabinet-.46*partition;
	return mix(vec3(1.,.57,.29),vec3(.61,.83,1.),smoothstep(.56,.76,fract(seed*7.))) * mix(value,cloth,curtain);
}
void fragment(){
	bool tower = world.x > 6500.0;
	if (!tower) {
		Front wall_finish = winter_wall(mat3(INV_VIEW_MATRIX)*VIEW,dot(VIEW,NORMAL),length(VERTEX));
		ALBEDO = wall_finish.colour;
		EMISSION = wall_finish.emission;
		NORMAL_MAP = wall_finish.normal;
		NORMAL_MAP_DEPTH = .67;
		ROUGHNESS = wall_finish.rough;
		METALLIC = wall_finish.metal;
		AO = wall_finish.ao;
	} else {
	vec2 cell = bays;
	vec2 uv = fract(cell);
	vec2 px = clamp(.65*fwidth(cell),vec2(.002),vec2(.22));
	// Independent room patterns on parallel facades. Avoid high-frequency sin hashes.
	vec3 seed3 = fract(vec3(floor(cell),floor(plane*2.))*vec3(.1031,.1030,.0973));
	seed3 += dot(seed3,seed3.yzx+33.33);
	float light = fract((seed3.x+seed3.y)*seed3.z);
	vec2 aperture_size = tower && brick ? vec2(.332,.342) : tower ? vec2(.46,.405) : vec2(.33,.275);
	vec2 dist = abs(uv-vec2(.5,.51));
	vec2 mask = 1.-smoothstep(aperture_size-px,aperture_size+px,dist);
	vec2 bar = smoothstep(vec2(.019,.018)-px,vec2(.019,.018)+px,abs(uv-vec2(.5,.62)));
	float aperture = mask.x*mask.y*bar.x*bar.y;
	vec2 joint = smoothstep(vec2(.001),px+.009,min(uv,1.-uv));
	float frame = joint.x*joint.y;
	vec2 st = metres / plate_m;
	// Offset the scanned plate without breaking horizontal mortar courses.
	if(!tower) st.x += fract(plane*.731);
	vec3 photo = texture(wall,st).rgb;
	vec3 stone = brick ? photo*mix(vec3(1.),tint.rgb,.33) : tint.rgb*(.45+1.45*photo);
	stone *= .68+.32*frame;
	float detail_m = length(VERTEX);
	float close_up = 1.-smoothstep(38.,85.,detail_m);
	float ledge = smoothstep(.02,.13,uv.y)* (1.-smoothstep(.13,.22,uv.y));
	float ambient = smoothstep(-.2,3.6,world.y);
	stone *= (.72+.28*ambient)*(1.-.24*ledge*close_up);
	// Dark inner reveal and a narrow weathered outer lip. Keep these in the
	// distant mesh when the raised joinery has been culled.
	float border = max(dist.x-aperture_size.x,dist.y-aperture_size.y);
	float surround = 1.-smoothstep(.018,.037+px.x,border);
	stone = mix(stone,tower ? vec3(.055,.085,.105) : vec3(.41,.39,.34),surround*.72);
	stone *= 1.-.38*close_up*(1.-smoothstep(.01,.042,abs(border)));
	if(frost>0.){
		float snow_line = 1.-smoothstep(.009,.05,abs(uv.y-.214));
		stone = mix(stone,vec3(.72,.81,.9),snow_line*frost*close_up);
	}
	vec3 glass = mix(vec3(.025,.056,.083),vec3(.19,.30,.36),clamp(VIEW.y+.45,0.,1.));
	if(tower){
		vec3 ray = reflect(-VIEW,NORMAL);
		float elevation = (INV_VIEW_MATRIX*vec4(ray,0.)).y;
		vec3 reflected = mix(horizon,zenith,smoothstep(-.08,.54,elevation));
		reflected = mix(vec3(.035,.048,.066),reflected,smoothstep(-.36,.02,elevation));
		glass = mix(glass,reflected,.38+.24*pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.));
		if(world.x<10000.){
			// Facet tint stays constant for a whole floor on a single elevation.
			float pane_hue = fract(plane*.173+floor(cell.y)*.021);
			vec3 cool = mix(vec3(.68,.82,.94),vec3(.94,.98,1.),pane_hue);
			glass *= brick ? vec3(.89,.77,.66) : cool;
		}
		glass *= .77+.23*light;
		if(after_dark){glass = mix(glass*vec3(.08,.14,.29),reflected,.55);}
	}
	glass *= (.78+.22*light) * (1.-.43*smoothstep(-.04,-.012,border));
	float roof = step(.6,abs(facing.y));
	float fade = (1.-smoothstep(100.,235.,length(VERTEX)))*(1.-smoothstep(.09,.22,px.x));
	aperture *= (1.-roof)*fade;
	ALBEDO = mix(mix(stone,glass,aperture),tower ? vec3(.16,.21,.24) : vec3(.67,.76,.83),roof);
	if(facing.y<-.6) ALBEDO = stone*.75;
	NORMAL_MAP = vec3(.5,.5,1.);
	vec2 arm = vec2(1.,.87);
	if(detail_m<85. && aperture<.99 && roof<.5) {
		NORMAL_MAP = texture(wall_n,st).rgb;
		arm = texture(wall_arm,st).rg;
	}
	float relief = (1.-aperture)*(1.-roof)*close_up;
	AO = mix(1.,arm.r,relief);
	if(!tower) {
		float seal = 1.-smoothstep(.01,.16,abs(border));
		float wear = (1.-smoothstep(.03,1.16,world.y))*(.32+.58*photo.r);
		AO *= 1.-relief*(.24*seal+.38*wear);
		ALBEDO *= 1.-wear*relief*vec3(.15,.23,.27);
	}
	ROUGHNESS = mix(mix(.87,clamp(arm.g,.42,.97),relief),.19,aperture);
	NORMAL_MAP_DEPTH = (brick ? .76 : .44)*relief;
	EMISSION = vec3(.96,.53,.22)*step(after_dark ? .56 : .81,light)*aperture*(after_dark ? 1.35 : .75);
	if(tower && aperture>0. && length(VERTEX)<72.){
		vec3 sight = mat3(INV_VIEW_MATRIX)*(-VIEW);
		float detail = 1.-smoothstep(38.,72.,length(VERTEX));
		float facing_view = clamp(dot(VIEW,NORMAL),0.,1.);
		float clear = detail*smoothstep(.05,.55,facing_view);
		vec3 room = office(uv,sight,facing,light);
		float lit = step(after_dark ? .56 : .81,light);
		EMISSION = mix(EMISSION,room*lit*(after_dark ? 1.35 : .75),clear);
		ALBEDO = mix(ALBEDO,room*.27,clear*.32);
	}
	if (!tower && aperture>0. && detail_m<51.) {
		// Curtain planes behind the sash shift against the outer frame.
		vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
		float angle = max(.18,dot(eye,facing));
		vec2 room = uv-.094*vec2(dot(cross(vec3(0.,1.,0.),facing),eye),eye.y)/angle;
		float pleat = .47+.12*cos(room.x*65.);
		float fabric = 1.-smoothstep(.02,.06,min(room.x-.16-.21*light,.79-room.x+.067*light));
		float inner = smoothstep(.19,.31,room.y)*(1.-smoothstep(.74,.82,room.y));
		float close = (1.-smoothstep(23.,51.,detail_m))*aperture;
		float shade = mix(.24+.76*inner,pleat,fabric);
		EMISSION *= mix(vec3(1.),mix(vec3(1.05,.87,.68),vec3(.68,1.04,1.42),step(.79,light))*shade,close);
		ALBEDO = mix(ALBEDO,vec3(.14,.128,.105)*shade,close*fabric*.65);
	}
	if(canal_city && roof<.5){
		float band = 1.-smoothstep(.012,.026,abs(fract((world.y-.25)/12.6)-.5));
		vec3 neon = mix(vec3(.08,.73,.76),vec3(1.,.29,.09),step(tint.b,tint.r));
		EMISSION += neon*band*fade*.86;
	}
	if(tower && world.x<10000.){
		// Group some lights by floor, keeping the office parallax visible.
		float office_wing = fract(floor(cell.y)*.437+floor(plane)*.115);
		EMISSION *= mix(vec3(.82,.94,1.22),vec3(1.09,.81,.59),smoothstep(.2,.8,office_wing));
		EMISSION *= mix(.27,1.,smoothstep(.13,.28,office_wing));
	}
	if(tower && echo_radius >= 0.){
		float radius = reverse_echo ? 224.-echo_radius : echo_radius;
		float band = 1.-smoothstep(1.,14.,abs(distance(world,vec3(8100.,49.,-100.))-radius));
		EMISSION += band*aperture*(reverse_echo ? vec3(.16,.92,1.) : vec3(1.45,.67,.16));
	}
	}
}
