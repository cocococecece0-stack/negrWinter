shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

// Two-sided leaf cards. Keep the original tint, cutout and transmitted
// light, without a glossy reflection lobe on these distant matte crowns.
uniform sampler2D foliage : source_color, filter_linear_mipmap, repeat_enable;

void fragment() {
	vec4 leaf = texture(foliage, UV) * COLOR;
	ALBEDO = leaf.rgb;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.36;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = 0.79;
	SPECULAR = 0.0;
	BACKLIGHT = vec3(0.17, 0.21, 0.08);
}
