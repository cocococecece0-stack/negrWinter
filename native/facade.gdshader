shader_type spatial;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_arm : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D brick : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float daylight = 0.;
varying vec3 w;
varying vec3 n;
varying vec3 block;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	block = MODEL_MATRIX[3].xyz;
}
float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x+q.y)*q.z);
}
// Coverage of an interval integrated over approximately one pixel. Never take
// derivatives of fract(): its discontinuity causes striping at distance.
float interval(float x, float lo, float hi, float aa) {
	return smoothstep(lo-aa,lo+aa,x)*(1.0-smoothstep(hi-aa,hi+aa,x));
}
void fragment() {
	bool front = abs(n.z) > abs(n.x);
	vec2 plane = vec2(front ? w.x : w.z, w.y);
	vec2 tex_uv = (abs(n.y) > .5 ? w.xz : plane) * .34;
	vec3 base = texture(stone,tex_uv).rgb;
	vec3 norm = texture(relief,tex_uv).rgb;
	vec3 arm = texture(stone_arm,tex_uv).rgb;
	float seed = hash21(floor(block.xz*.25));
	vec3 tint = mix(vec3(.69,.71,.74),vec3(.95,.84,.69),seed);
	// Each block has a stable native material family, with smaller-scale
	// texture coordinates that match the physical mortar joint pitch.
	if(seed>.66) {
		base=texture(brick,tex_uv*.85).rgb;
		norm=texture(brick_normal,tex_uv*.85).rgb;
		arm=vec3(.90,texture(brick_rough,tex_uv*.85).r,0.);
		tint=vec3(.84,.68,.59);
	} else if(seed>.35) {
		base=texture(plaster,tex_uv*.71).rgb;
		norm=texture(plaster_normal,tex_uv*.71).rgb;
		arm=vec3(.96,.73,0.);
		tint=mix(vec3(.94,.92,.87),vec3(.67,.73,.72),seed);
	}
	float grime = texture(stone,plane*.021+vec2(seed*4.,seed*7.)).r;
	tint *= .72 + .28*smoothstep(.07,.7,grime);
	tint *= mix(.69,1.,smoothstep(.2,3.2,w.y));
	vec2 coord = vec2((plane.x - (front? block.x:block.z)) / mix(2.52,3.15,step(.6,seed)), (plane.y-0.40)/3.65);
	vec2 f = fract(coord);
	vec2 footprint = max(fwidth(coord),vec2(.001));
	vec2 aa = min(footprint * .52,vec2(.18));
	float vertical = (1.0-step(.5,abs(n.y)));
	float opening = interval(f.x,.118,.882,aa.x)*interval(f.y,.15,.87,aa.y)*vertical;
	float reveal = interval(f.x,.147,.853,aa.x)*interval(f.y,.18,.835,aa.y);
	float frame = interval(f.x,.48,.52,aa.x) + interval(f.y,.679,.705,aa.y);
	float pane = opening * reveal * (1.-clamp(frame,0.,1.));
	float occupancy = hash21(floor(coord) + floor(block.xz*.46) + n.xz*41.);
	vec3 eye = normalize(CAMERA_POSITION_WORLD-w);
	vec2 eye_plane = vec2(front ? eye.x : eye.z,eye.y);
	vec2 interior = f + clamp(eye_plane / max(abs(dot(eye,n)),.27),vec2(-2.),vec2(2.))*.066;
	float curtain = interval(interior.x,.31,.74,aa.x)*.66+.22;
	float blind = mix(1.,.66+.34*cos(interior.y*38.),step(.69,occupancy)*(1.-smoothstep(.012,.082,footprint.y)));
	float lamp = smoothstep(.38,.65,occupancy) * curtain * blind;
	float room_wall = mix(.52,1.,smoothstep(.14,.88,interior.y));
	float room_divider = mix(.82,1.,smoothstep(.06,.21,abs(fract(interior.x+.29)-.5)));
	vec3 light_color = mix(vec3(1.,.66,.37),vec3(.63,.80,1.),smoothstep(.93,.99,occupancy));
	// Replace distant subpixel windows with their area-average, not hard
	// thresholds: the skyline remains readable without shimmering on rotation.
	float distant = smoothstep(.18,.62,max(footprint.x,footprint.y));
	vec3 wall = base*tint;
	vec3 glass = mix(vec3(.042,.066,.085),vec3(.15,.19,.21),seed);
	glass *= room_wall*room_divider;
	ALBEDO = mix(mix(mix(wall,wall*.57,opening),glass,pane),mix(wall,glass,.42),distant*vertical);
	METALLIC = .045*pane;
	SPECULAR = mix(.42,.68,pane);
	ROUGHNESS = mix(clamp(arm.g,.42,.94), mix(.19,.29,seed), pane);
	AO = mix(arm.r, .88, opening);
	NORMAL_MAP = mix(norm,vec3(.5,.5,1.),opening);
	NORMAL_MAP_DEPTH = .68;
	EMISSION = mix(light_color*lamp*pane,vec3(.089,.052,.031)*vertical,distant)*.60*mix(1.,.06,daylight);
}
