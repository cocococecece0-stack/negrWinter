#include "res://native/vegetation/wind.gdshaderinc"
uniform sampler2D plate : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal,filter_linear_mipmap_anisotropic;
uniform sampler2D arm : filter_linear_mipmap_anisotropic;
uniform sampler2D frost : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float stem_height=1.;
varying vec4 grade;
varying vec3 world;
varying float height;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	height=clamp(VERTEX.y/stem_height,0.,1.);
	grade=INSTANCE_CUSTOM;
#ifdef LEAF
	VERTEX=bend_species(VERTEX,MODEL_MATRIX,height*.08,height*.12,SHRUB_RESPONSE);
#endif
}
void fragment(){
	vec4 surface=texture(plate,UV);
	vec3 orm=texture(arm,UV).rgb;
	vec2 n=texture(relief,UV).xy;
	float sunward=max(0.,(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y);
	float snow=smoothstep(.41,.8,sunward+.22*(n.y-.5))*grade.r;
	float wet=min(1.,.47*grade.g+flora_weather.x)*(1.-snow);
	vec3 albedo=surface.rgb*mix(vec3(.77,.87,.81),vec3(1.14,1.08,.94),grade.b);
#ifdef LEAF
	ALPHA=surface.a;
	ALPHA_SCISSOR_THRESHOLD=.43;
	if(!FRONT_FACING) NORMAL=-NORMAL;
	albedo=mix(albedo,albedo.g*vec3(1.17,.79,.42),grade.r*.92);
	BACKLIGHT=vec3(.12,.15,.05);
	snow*=.28;
#else
	// Lichen on the north-facing portion, dark basalt on the pass.
	// Use the light-facing side of the cut. Keep mineral values in
	// the same range as the surrounding basalt and granite plates.
	vec3 stone=mix(vec3(1.04,1.09,1.06),vec3(.88,.94,1.06),grade.a);
	albedo*=stone;
	if(stem_height>6.) albedo*=vec3(1.38,1.43,1.49);
	albedo=mix(albedo,albedo*vec3(.71,1.04,.54),grade.g*sunward*.68);
#endif
	if(snow>.01) albedo=mix(albedo,texture(frost,world.xz*.5).rgb*.84,snow*.84);
	ALBEDO=albedo*(.74+.26*smoothstep(.04,.51,height))*(1.-.26*wet);
	AO=orm.r*(.67+.33*smoothstep(.01,.46,height));
	NORMAL_MAP=vec3(n,1.);
	NORMAL_MAP_DEPTH=1.12*(1.-smoothstep(65.,185.,length(VERTEX)));
	ROUGHNESS=mix(clamp(orm.g,.69,.94),.91,snow)*(1.-.39*wet);
	METALLIC=orm.b;
}
