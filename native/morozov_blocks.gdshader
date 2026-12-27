shader_type spatial;
uniform sampler2D wall : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_arm : filter_linear_mipmap, repeat_enable;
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
void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX)*NORMAL);
	tint = COLOR;
	vec3 axis = abs(NORMAL.y) > .5 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = cross(axis,NORMAL);
	BINORMAL = axis;
	metres = vec2(dot(world,TANGENT),dot(world,axis));
}
// Project the sight line through a recessed window onto the first wall,
// floor or ceiling of a 1.6 x 3.15 m bay. No extra geometry or screen reads.
vec3 office(vec2 uv, vec3 sight, vec3 face, float seed) {
	vec2 slope = vec2(abs(face.x) > .5 ? sight.z : sight.x, sight.y);
	slope /= vec2(1.6,3.15) * max(.035,abs(dot(sight,face)));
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
	float x = abs(facing.x) > .5 ? world.z : world.x;
	vec2 cell = vec2(x / (tower ? 1.6 : 3.15), (world.y-.25)/3.15);
	vec2 uv = fract(cell);
	// Independent room patterns on parallel facades. Avoid high-frequency sin hashes.
	float plane = abs(facing.x)>.5 ? world.x : world.z;
	vec3 seed3 = fract(vec3(floor(cell),floor(plane*2.))*vec3(.1031,.1030,.0973));
	seed3 += dot(seed3,seed3.yzx+33.33);
	float light = fract((seed3.x+seed3.y)*seed3.z);
	float pane = step(tower ? .065 : .21,abs(uv.x-.5));
	float aperture = step(abs(uv.x-.5),tower ? .46 : .33)*step(abs(uv.y-.51),tower ? .405 : .275);
	aperture *= step(.019,abs(uv.x-.5))*step(.018,abs(uv.y-.62));
	float frame = step(.025,uv.y)*step(.018,uv.x);
	vec2 st = metres / (brick ? 3.0 : 1.0);
	vec3 photo = texture(wall,st).rgb;
	vec3 stone = brick ? photo*mix(vec3(1.),tint.rgb,.33) : tint.rgb*(.45+1.45*photo);
	stone *= .76+.24*frame;
	float detail_m = length(VERTEX);
	float close_up = 1.-smoothstep(38.,85.,detail_m);
	float ledge = smoothstep(.02,.13,uv.y)* (1.-smoothstep(.13,.22,uv.y));
	float ambient = smoothstep(-.2,3.6,world.y);
	stone *= (.72+.28*ambient)*(1.-.24*ledge*close_up);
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
		glass *= .77+.23*light;
		if(after_dark){glass = mix(glass*vec3(.08,.14,.29),reflected,.55);}
	}
	glass *= .76+.24*pane;
	float roof = step(.6,abs(facing.y));
	float fade = 1.-smoothstep(100.,235.,length(VERTEX));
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
	if(canal_city && roof<.5){
		float band = 1.-smoothstep(.012,.026,abs(fract((world.y-.25)/12.6)-.5));
		vec3 neon = mix(vec3(.08,.73,.76),vec3(1.,.29,.09),step(tint.b,tint.r));
		EMISSION += neon*band*fade*.86;
	}
	if(tower && echo_radius >= 0.){
		float radius = reverse_echo ? 224.-echo_radius : echo_radius;
		float band = 1.-smoothstep(1.,14.,abs(distance(world,vec3(8100.,49.,-100.))-radius));
		EMISSION += band*aperture*(reverse_echo ? vec3(.16,.92,1.) : vec3(1.45,.67,.16));
	}
}
