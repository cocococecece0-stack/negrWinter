shader_type spatial;
render_mode cull_disabled;

// Original tree cards with CC0 fir photograph and a restrained frost tint.
uniform sampler2D needles : source_color, filter_linear_mipmap_anisotropic;
void fragment() {
	vec4 leaf = texture(needles, UV);
	float frost = smoothstep(0.17, 0.52, leaf.g) * (0.30 + 0.12 * sin(UV.x * 43.0 + UV.y * 31.0));
	ALBEDO = mix(leaf.rgb * COLOR.rgb * vec3(0.78, 0.92, 0.96), vec3(0.69, 0.78, 0.86), frost);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.30;
	ROUGHNESS = 0.90;
}
