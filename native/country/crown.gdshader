shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D plate : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform float load_snow = 0.;
uniform bool fir = true;
varying vec3 habitat;
varying float v;
#include "res://native/vegetation/stands.gdshaderinc"
varying flat vec3 form_mask;

void vertex(){
	// Four 384 px bakes per species. Guard each mip against neighbouring
	// crowns. Reflect the selected plate only, never the entire atlas.
	float index=round(INSTANCE_CUSTOM.x*7.);
	float quadrant=floor(index*.5);
	vec2 cell=vec2(mod(quadrant,2.),floor(quadrant*.5));
	float u=(UV.x-.5)*(fir?mix(.19,.75,UV.y):mix(.98,.74,UV.y));
	v=mix(.095,.922,UV.y);
	UV=.5*(cell+vec2(.5+u*(1.-2.*mod(index,2.)),v));
	habitat=INSTANCE_CUSTOM.yzw;
	vec3 side=INV_VIEW_MATRIX[0].xyz;
	side=normalize(vec3(side.x,0.,side.z));
	vec3 centre=MODEL_MATRIX[3].xyz;
	float woods=fir ? open_country(centre.xz) : 0.;
	vec3 crown=cone_family(habitat,INSTANCE_CUSTOM.x,woods);
	form_mask=vec3(woods,crown.yz);
	u*=crown.x;
	float distance_xz=length(centre.xz-CAMERA_POSITION_WORLD.xz);
	float interior=mix(.61,1.,smoothstep(29.,87.,distance_xz));
	vec3 point=centre+side*(13.4*u*length(MODEL_MATRIX[0].xyz)*interior);
	point.y+=((.5-v)*13.4+5.24)*length(MODEL_MATRIX[1].xyz);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.);
	NORMAL=vec3(0.,1.,0.);
}
void fragment(){
	vec4 c=texture(plate,UV);
	ALPHA=c.a;
	ALPHA_SCISSOR_THRESHOLD=.215;
	float rime=smoothstep(.024,.15,c.g)*smoothstep(.12,.48,1.-v);
	float snow=(fir?load_snow:.07)*rime*habitat.x;
	vec3 leaf=c.rgb*mix(vec3(1.03,1.01,.93),vec3(.77,1.11,1.09),habitat.y)*(.89+.34*habitat.z);
	leaf=needles_in_shade(leaf,habitat,1.-v,form_mask.x)*form_mask.z;
	snow*=mix(1.,form_mask.y*(.66+.34*(1.-v)),form_mask.x);
	ALBEDO=mix(leaf,vec3(.51,.58,.64),snow*.83);
	ROUGHNESS=.84;
}
