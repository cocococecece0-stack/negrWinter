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
varying vec3 st;
varying float top;
void vertex() {
	vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	st = vec3(world.xz+world.y*vec2(.38,.21),world.y);
	top = abs(normalize(mat3(MODEL_MATRIX)*NORMAL).y);
}
void fragment() {
	vec4 leaf = texture(needles,UV);
	vec2 snow_st = st.xy*.5;
	vec3 snow = texture(powder_diffuse,snow_st).rgb;
	float crust = snow.g;
	float shelter = smoothstep(.45,3.6,st.z);
	// Thin tips shed snow. Dense overlapping shoots hold a layer in
	// the forks while the lower shaded sprays stay green.
	float fork = smoothstep(.34,.86,leaf.a);
	float bed = .56*crust+.34*top+.28*leaf.g+.31*load_snow+.092*fork-.093*(1.-shelter);
	float cover = smoothstep(.827,1.04,bed)*smoothstep(.14,.68,leaf.a);
	float shade = .56+.44*smoothstep(.15,3.7,st.z);
	vec3 green = leaf.rgb*COLOR.rgb*vec3(.55,.77,.69);
	vec3 orm = texture(needle_arm,UV).rgb;
	vec3 relief = texture(needle_n,UV).rgb;
	if (cover>.01) {
		orm = mix(orm,texture(powder_arm,snow_st).rgb,cover);
		relief = mix(relief,texture(powder_nor_gl,snow_st).rgb,cover);
	}
	if (!FRONT_FACING) NORMAL = -NORMAL;
	NORMAL_MAP = relief;
	NORMAL_MAP_DEPTH = 1.05*(1.-smoothstep(9.,24.,length(VERTEX)));
	METALLIC = orm.b;
	AO = orm.r*shade;
	ALBEDO = mix(green,snow*vec3(.91,.955,.997),cover)*shade;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = mix(.34,.21,smoothstep(9.,32.,length(VERTEX)));
	BACKLIGHT = green*.18*(1.-cover);
	ROUGHNESS = mix(.43+.37*orm.g,.85+.13*orm.g,cover);
}
