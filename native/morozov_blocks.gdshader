shader_type spatial;
uniform sampler2D wall : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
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
	bool tower = world.x > 5400.0;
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
	glass *= .76+.24*pane;
	float roof = step(.6,facing.y);
	float fade = 1.-smoothstep(100.,235.,length(VERTEX));
	aperture *= (1.-roof)*fade;
	ALBEDO = mix(mix(stone,glass,aperture),tower ? vec3(.16,.21,.24) : vec3(.67,.76,.83),roof);
	ROUGHNESS = mix(.87,.19,aperture);
	NORMAL_MAP = texture(wall_n,st).rgb;
	NORMAL_MAP_DEPTH = (brick ? .76 : .44)*(1.-aperture)*(1.-roof)*fade;
	EMISSION = vec3(.96,.53,.22)*step(.81,light)*aperture*.75;
}
