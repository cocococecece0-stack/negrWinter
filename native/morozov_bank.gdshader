shader_type spatial;
#include "res://native/morozov_plate.gdshaderinc"
uniform sampler2D snow : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D snow_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float frost = .36;
varying vec2 planar;
varying float packed_height;

void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	planar = vec2(p.x,-p.z);
	packed_height = max(0.,VERTEX.y);
	// Sink below grade before refreshing the visible list. No alpha pass.
	float close = 1.-smoothstep(16.,26.,distance(CAMERA_POSITION_WORLD,p));
	VERTEX.y = mix(-.035,VERTEX.y*(.86+.34*frost),close);
	// Keep the world-aligned grain stable when rotating a cut by 90 degrees.
	TANGENT = normalize(cross(vec3(0.,0.,-1.),NORMAL));
	BINORMAL = normalize(cross(NORMAL,TANGENT));
}

void fragment() {
	float px = max(length(dFdx(planar)),length(dFdy(planar)));
	vec4 salt;
	vec4 data;
	ground_plate(planar,vec2(0.),2.,px,salt,data);
	vec3 fresh = texture(snow,planar*.52).rgb*vec3(.64,.73,.79);
	vec3 grain = texture(snow_n,planar*.52).rgb;
	float crest = smoothstep(.03,.20,packed_height+.12*(salt.a-.58)+.095*(frost-.36));
	float wind = clamp(.21+.76*crest+.11*frost,0.,1.);
	ALBEDO = mix(salt.rgb*vec3(1.04,1.01,.95),fresh,wind);
	AO = data.b*(.71+.29*crest);
	NORMAL_MAP = mix(vec3(data.rg,1.),grain,wind);
	NORMAL_MAP_DEPTH = .57;
	ROUGHNESS = mix(data.a*.78,.92,wind);
}
