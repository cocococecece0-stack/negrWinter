shader_type spatial;
render_mode cull_disabled;
// The twig photograph supplies the branch pattern. Wind crust is in
// world metres, so adjacent cards do not repeat the same snow islands.
uniform sampler2D needles : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D powder : source_color, filter_linear_mipmap, repeat_enable;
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
	float crust = texture(powder,st.xy*.67).g;
	float bed = .59*crust+.33*top+.42*leaf.g+.28*load_snow;
	float cover = smoothstep(.827,1.04,bed)*smoothstep(.14,.68,leaf.a);
	float shade = .56+.44*smoothstep(.15,3.7,st.z);
	vec3 green = leaf.rgb*COLOR.rgb*vec3(.47,.73,.66);
	ALBEDO = mix(green,vec3(.67,.73,.78)*(.51+.43*crust),cover)*shade;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = .245;
	ROUGHNESS = .83+.12*cover;
}
