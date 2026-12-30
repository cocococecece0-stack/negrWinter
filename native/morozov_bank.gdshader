shader_type spatial;
#include "res://native/morozov_plate.gdshaderinc"
uniform sampler2D snow : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D snow_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D frozen_diffuse : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D frozen_nor_gl : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D frozen_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float frost = .36;
varying vec2 planar;
varying float packed_height;
varying flat float ice;

void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	planar = vec2(p.x,-p.z);
	vec3 size_m = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	float scale_y = size_m.y;
	// MultiMesh stretches the small hummocks along the kerb. Undo that
	// stretch on the normals so the end caps do not shade like cliffs.
	if (size_m.z>1.26) {
		NORMAL = normalize(NORMAL/size_m*vec3(.78,1.,.44));
	}
	ice = 1.-step(.04,scale_y);
	// Erode the toe in street metres, independently of instance rotation.
	float ridge = textureLod(ground_ch,(16.+fract(planar/2.)*736.)/1536.,3.).a;
	float drift = textureLod(ground_ch,(16.+fract(planar/5.6)*736.)/1536.,4.).a;
	float rise = VERTEX.y*mix(.96,1.,ice)+(clamp(ridge-.56,-.24,.24)*.29+.28*(drift-.53))*(1.-ice);
	// Melt scallops in both directions. The low edge stays below grade.
	VERTEX.xz += vec2(ridge-.51,drift-.53)*.34*(1.-ice);
	// The Blender skirt and both cut ends are at -40/-42 mm. Do not
	// let the two height samples displace these open edges above grade.
	float relief_weight = smoothstep(-.032,.064,VERTEX.y);
	rise = mix(VERTEX.y,rise,relief_weight);
	packed_height = max(0.,rise*scale_y);
	// Sink below grade before refreshing the visible list. No alpha pass.
	float close = 1.-smoothstep(16.,26.,distance(CAMERA_POSITION_WORLD,p));
	float height = rise*scale_y*(.86+.34*frost);
	// The same shader also draws thin ice and windrows on raised kerbs.
	if (VERTEX.y<-.032) height = min(height,-.103-MODEL_MATRIX[3].y);
	VERTEX.y = mix(-.14,height,close)/scale_y;
	// Keep the world-aligned grain stable when rotating a cut by 90 degrees.
	vec3 north = -vec3(MODEL_MATRIX[0].z/size_m.x,0.,MODEL_MATRIX[2].z/size_m.z);
	TANGENT = normalize(cross(north,NORMAL));
	BINORMAL = normalize(cross(NORMAL,TANGENT));
}

void fragment() {
	float px = max(length(dFdx(planar)),length(dFdy(planar)));
	vec4 salt;
	vec4 data;
	ground_plate(planar,vec2(0.),2.,px,salt,data);
	vec3 fresh = texture(snow,planar*.52).rgb*vec3(.88,.925,.98);
	vec3 grain = texture(snow_n,planar*.52).rgb;
	float storm = smoothstep(.54,.94,frost);
	float crest = smoothstep(.016,.157,packed_height+.086*(salt.a-.55));
	float splash = (1.-crest)*(.96-.57*storm);
	float thaw = max(ice,splash*smoothstep(.21,.58,.71-salt.a));
	vec3 slush = salt.rgb*mix(vec3(.92,.91,.87),vec3(.65,.545,.45),splash);
	float granular = smoothstep(.29,.74,salt.a+.36*crest-.15*data.b);
	float cover = clamp(.34+.42*crest+.41*granular+.24*storm,0.,1.)*(1.-ice);
	ALBEDO = mix(slush,fresh,cover)*(1.-.33*thaw);
	ALBEDO *= mix(vec3(1.),vec3(.58,.535,.51),ice);
	float silt = smoothstep(.32,.67,1.-salt.a+.17*(1.-data.b))*splash*(1.-ice);
	float blade = (1.-smoothstep(.026,.167,packed_height+.047*(salt.a-.4)))*(1.-ice);
	ALBEDO *= mix(vec3(1.),vec3(.48,.401,.333),max(silt,blade*(.57+.27*granular)*(1.-.72*storm)));
	ALBEDO *= (.86+.14*crest)*(1.+vec3(.072,.12,.18)*cover);
	AO = data.b*(.8+.2*crest);
	NORMAL_MAP = mix(vec3(data.rg,1.),grain,cover);
	NORMAL_MAP_DEPTH = .79-.48*thaw;
	SPECULAR = .26;
	ROUGHNESS = mix(mix(max(.51,data.a),.91,cover),.16,thaw);
	if (ice>.5 && abs(planar.x)<5.3 && abs(planar.y)<21.) {
		vec2 st = planar/2.5;
		vec3 orm = texture(frozen_arm,st).rgb;
		vec3 trapped = texture(frozen_diffuse,st).rgb;
		vec2 chips = texture(frozen_nor_gl,st).rg;
		float fill = smoothstep(.43,.72,.86-salt.a+.31*orm.r)*(1.-.83*storm);
		vec3 under = mix(slush,vec3(.042,.061,.072),.68);
		ALBEDO = mix(under,trapped,.16+.48*storm+.22*(1.-fill));
		AO = orm.r*data.b;
		METALLIC = orm.b;
		NORMAL_MAP = vec3(chips,1.);
		NORMAL_MAP_DEPTH = mix(1.18,.25,fill);
		ROUGHNESS = mix(.45+.43*orm.g,.048+.065*orm.g,fill);
	}
}
