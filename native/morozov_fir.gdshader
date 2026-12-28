shader_type spatial;
render_mode cull_disabled;
// The twig photograph supplies the branch pattern. Wind crust is in
// world metres, so adjacent cards do not repeat the same snow islands.
uniform sampler2D needles : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D needle_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D needle_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D powder_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D powder_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D powder_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float load_snow = .36;
#include "res://native/vegetation/wind.gdshaderinc"
varying vec3 st;
varying float top;
void vertex() {
	vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	st = vec3(world.xz+world.y*vec2(.38,.21),world.y);
	top = abs(normalize(mat3(MODEL_MATRIX)*NORMAL).y);
	float tip = (1.-smoothstep(.08,.99,UV.y))*smoothstep(.1,.8,VERTEX.y);
	float load = 1.-.26*flora_weather.y;
	VERTEX = bend_plant(VERTEX,MODEL_MATRIX,.045*branch_flex(VERTEX)+tip*(.069+.084*smoothstep(.7,8.,VERTEX.y))*load,.13*tip+.032*branch_flex(VERTEX));
}
void fragment() {
	vec4 leaf = texture(needles,UV);
	vec2 snow_st = st.xy*.5;
	vec3 snow = texture(powder_diffuse,snow_st).rgb;
	// Both photographs are sampled in linear light. The snow scan's
	// middle 80% is ~0.38..0.56, not the 0.65..0.77 of the source JPG.
	float crust = smoothstep(.35,.62,snow.g);
	float shelter = smoothstep(.45,3.6,st.z);
	// UV.y runs from 1 at the branch root to 0 at the tip. Use slope
	// and exposure for accumulation, independently of alpha mip coverage.
	float tip = 1.-smoothstep(.08,.92,UV.y);
	float bed = .36*top+.32*crust+.15*shelter+.16*tip+.25*load_snow+.046*flora_weather.y;
	float storm = smoothstep(.54,.94,load_snow);
	// Thin plates of frost persist along exposed twigs even on low-slope
	// cards. Keep the interiors green; never recolor the needles' alpha.
	float shelf = smoothstep(.36,.90,.47*top+.30*tip+.23*crust+.12*shelter);
	float cover = max(smoothstep(.64,.91,bed),storm*shelf*(.43+.31*crust));
	float shade = mix(.79,1.,shelter);
	vec3 green = leaf.rgb*mix(vec3(1.),COLOR.rgb,.55)*vec3(.95,1.23,1.04);
	// Cold diffuse skylight, not emissive snow or an overall scene grade.
	// The photographed, compact snow averages 0.48 linear. Fresh powder
	// is less absorbent (~0.66 here), but retains the scan's local relief.
	float grain = dot(snow,vec3(.213,.715,.072));
	vec3 powder = mix(snow*vec3(.91,.955,.997),(.31+.73*grain)*vec3(.95,1.,1.045),storm);
	green = mix(green,green*vec3(.88,1.13,1.18),storm);
	vec3 orm = texture(needle_arm,UV).rgb;
	vec3 relief = texture(needle_n,UV).rgb;
	if (cover>.01) {
		orm = mix(orm,texture(powder_arm,snow_st).rgb,cover);
		relief = mix(relief,texture(powder_nor_gl,snow_st).rgb,cover);
	}
	// Branch cards represent a volume of needles. Bias even the shaded
	// underside towards the sky, preserving the actual needle relief.
	vec3 up = VIEW_MATRIX[1].xyz;
	vec3 face = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(face+up*(.36+.42*cover));
	NORMAL_MAP = relief;
	NORMAL_MAP_DEPTH = .76*(1.-.52*cover*storm)*(1.-smoothstep(9.,24.,length(VERTEX)));
	METALLIC = 0.;
	AO = mix(1.,orm.r,.78)*shade;
	ALBEDO = mix(green,powder,cover);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = mix(.34,.21,smoothstep(9.,32.,length(VERTEX)));
	BACKLIGHT = mix(green*.32,powder*(.087+.12*storm),cover);
	ROUGHNESS = mix(.43+.37*orm.g,.85+.13*orm.g,cover);
}
