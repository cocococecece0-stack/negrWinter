shader_type spatial;
render_mode cull_disabled,specular_schlick_ggx;
#include "res://native/rendering/v4/inputs.gdshaderinc"
#include "res://native/rendering/wave4/sky/aurora.gdshaderinc"
#include "res://native/rendering/v4/cloud_return.gdshaderinc"
uniform vec3 coat:source_color;
varying vec3 coach_coord;
void vertex(){coach_coord=VERTEX;}
void fragment(){
	vec3 ray=normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
	float facing=clamp(dot(NORMAL,VIEW),0.,1.);
	vec3 surface=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	float level=surface.y-MODEL_MATRIX[3].y;
	vec3 up=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	float film=max(WorldWetness,rv_ice*.54);
	vec2 dust=coach_coord.xz*vec2(27.,18.);
	float fleck=rv_seed(floor(dust+coach_coord.y*43.));
	float speckle=(fleck-.5)*(1.-smoothstep(.12,.78,length(fwidth(dust))));
	float skirt=1.-smoothstep(.13,.65,level+speckle*.084);
	float salt=skirt*clamp(.11+.27*SnowCover+.13*film+.15*speckle,0.,.58);
	float roof=smoothstep(.41,.93,up.y)*smoothstep(.97,1.45,level);
	float cap=roof*SnowCover*(.14+.105*speckle);
	ALBEDO=mix(mix(coat,vec3(.134,.119,.102),salt),vec3(.525,.567,.591),cap);
	ROUGHNESS=mix(.304,.209,film)+.164*skirt+.107*roof+.032*speckle;
	CLEARCOAT=.183+.072*film-.083*roof;
	CLEARCOAT_ROUGHNESS=.27-.066*film+.119*roof;
	METALLIC=.31;
	// Keep the local probe on shaded body panels. Only replace part of
	// the sky-facing lobe, particularly on a wet bonnet.
	float open_sky=smoothstep(.12,.73,up.y)*smoothstep(.03,.41,ray.y)*(1.-skirt);
	RADIANCE=vec4(rv_cloud_return(surface,ray,ROUGHNESS)*.70,open_sky*(.21+film*.31)*(1.-.55*roof));
	SPECULAR=.365;
	EMISSION=polar_light(ray,rv_seconds,rv_aurora)*(.164+.38*pow(1.-facing,3.))*(1.-skirt);
	EMISSION+=rv_return(surface,ray,.061)*film*.12;
	vec3 rv_n=up;
	#include "res://native/rendering/v4/display.gdshaderinc"
}
