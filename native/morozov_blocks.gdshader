shader_type spatial;
uniform sampler2D wall : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float echo_radius = -1.0;
uniform bool reverse_echo = false;
uniform bool after_dark = false;
uniform vec3 horizon : source_color = vec3(0.996, 0.467, 0.494);
uniform vec3 zenith : source_color = vec3(0.251, 0.404, 0.518);
uniform bool brick = false;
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
void fragment(){
	bool tower = world.x > 6500.0;
	float x = abs(facing.x) > .5 ? world.z : world.x;
	vec2 cell = vec2(x / (tower ? 1.6 : 3.15), (world.y-.25)/3.15);
	vec2 uv = fract(cell);
	float light = fract(sin(dot(floor(cell),vec2(13.37,91.73)))*4375.51);
	float pane = step(tower ? .065 : .21,abs(uv.x-.5));
	float aperture = step(abs(uv.x-.5),tower ? .46 : .33)*step(abs(uv.y-.51),tower ? .405 : .275);
	aperture *= step(.019,abs(uv.x-.5))*step(.018,abs(uv.y-.62));
	float frame = step(.025,uv.y)*step(.018,uv.x);
	vec2 st = metres*(brick ? .46 : .31);
	vec3 photo = texture(wall,st).rgb;
	vec3 stone = brick ? photo*mix(vec3(1.),tint.rgb,.33) : tint.rgb*(.45+1.45*photo);
	stone *= .76+.24*frame;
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
	float roof = step(.6,tower ? abs(facing.y) : facing.y);
	float fade = 1.-smoothstep(100.,235.,length(VERTEX));
	aperture *= (1.-roof)*fade;
	ALBEDO = mix(mix(stone,glass,aperture),tower ? vec3(.16,.21,.24) : vec3(.67,.76,.83),roof);
	ROUGHNESS = mix(.87,.19,aperture);
	NORMAL_MAP = texture(wall_n,st).rgb;
	NORMAL_MAP_DEPTH = (brick ? .76 : .44)*(1.-aperture)*(1.-roof)*fade;
	EMISSION = vec3(.96,.53,.22)*step(after_dark ? .56 : .81,light)*aperture*(after_dark ? 1.35 : .75);
	if(tower && echo_radius >= 0.){
		float radius = reverse_echo ? 224.-echo_radius : echo_radius;
		float band = 1.-smoothstep(1.,14.,abs(distance(world,vec3(8100.,49.,-100.))-radius));
		EMISSION += band*aperture*(reverse_echo ? vec3(.16,.92,1.) : vec3(1.45,.67,.16));
	}
}
