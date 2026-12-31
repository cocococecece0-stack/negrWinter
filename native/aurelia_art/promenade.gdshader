shader_type spatial;
#include "res://native/environment/conditions.gdshaderinc"
// One opaque, visit-local surface for the promenade kit. Real retained rain
// film, not a second reflected viewport or a pre-rendered background.
uniform sampler2D stone_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tile_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tile_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D tile_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
varying flat float material_kind;
varying vec3 plan;
varying vec2 metric_uv;
float cell_noise(vec2 p) {
	return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);
}
float grit(vec2 p) {
	vec2 k=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(cell_noise(k),cell_noise(k+vec2(1,0)),f.x),
		mix(cell_noise(k+vec2(0,1)),cell_noise(k+vec2(1,1)),f.x),f.y);
}
void vertex() {
	material_kind=UV.x;
	plan=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	TANGENT=abs(NORMAL.y)>.7?vec3(1,0,0):normalize(cross(vec3(0,1,0),NORMAL));
	BINORMAL=normalize(cross(NORMAL,TANGENT));
	// Metric UV axes exactly follow the generated tangent frame so the
	// repository's OpenGL (+Y) normal maps need no ad-hoc inversion.
	metric_uv=vec2(dot(plan,normalize(mat3(MODEL_MATRIX)*TANGENT)),dot(plan,normalize(mat3(MODEL_MATRIX)*BINORMAL)));
}
void fragment() {
	vec3 pigment=pow(COLOR.rgb,vec3(2.2));
	vec3 base=pigment;
	ALBEDO=base;
	ROUGHNESS=.78;
	SPECULAR=.31;
	if (material_kind==0. || material_kind==9.) {
		bool paving=material_kind==9.;
		vec2 q=metric_uv;
		vec2 uv=q*(paving?.53:.79);
		vec3 stone=paving?texture(tile_diff,uv).rgb:texture(stone_diff,uv).rgb;
		vec3 arm=paving?texture(tile_arm,uv).rgb:texture(stone_arm,uv).rgb;
		float shelter=0.;
		// The three canopies sit over their existing tables, on the east
		// side of the west walkway. The open stone remains damp after rain.
		for (int j=0;j<3;j++) {
			float z= j==0?263.: (j==1?339.:371.);
			shelter=max(shelter,1.-smoothstep(1.15,1.82,length(plan.xz-vec2(6958.23,z))));
		}
		float film=world_film.y*(paving?(1.-.82*shelter):.18);
		float puddle=smoothstep(.49,.71,.57*grit(q*.58)+.43*grit(q*1.7)+.32*film);
		float wet=clamp(film*(.32+.68*puddle),.0,1.);
		base=mix(stone,stone*pigment*2.15,.54);
		ALBEDO=base*mix(.94,.56,wet);
		ROUGHNESS=mix(clamp(.64+.22*arm.g,.67,.88),.14,wet);
		AO=mix(.91,arm.r,.65);
		SPECULAR=mix(.27,.53,wet);
		NORMAL_MAP=paving?texture(tile_nor_gl,uv).rgb:texture(stone_nor_gl,uv).rgb;
		NORMAL_MAP_DEPTH=mix(.7,.23,wet);
	} else if(material_kind==1.) {
		METALLIC=.72;
		ROUGHNESS=.41;
		ALBEDO=base*(.78+.24*grit(plan.xz*46.));
	} else if(material_kind==2.) {
		// Blind storefront glazing belongs to genuinely solid street walls;
		// use a dark reflective facing, not a fictional traversable room.
		ROUGHNESS=.24;
		METALLIC=.14;
		SPECULAR=.47;
		ALBEDO=mix(base,vec3(.035,.065,.079),.27);
	} else if(material_kind==3.) {
		EMISSION=base*.72;
		ROUGHNESS=.64;
	} else if(material_kind==10.) {
		vec2 weave=sin(plan.xz*180.);
		ALBEDO=base*(.86+.10*grit(plan.xz*9.)+.04*weave.x*weave.y);
		ROUGHNESS=.91;
	} else if(material_kind==8.) {
		float grain=grit(vec2(plan.x*42.,plan.z*3.));
		ALBEDO=base*(.66+.53*grain);
		ROUGHNESS=.76;
	} else {
		ROUGHNESS=.59;
		ALBEDO=base*(.88+.15*grit(plan.xz*38.));
	}
}
