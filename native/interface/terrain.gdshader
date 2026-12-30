shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D survey : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 bounds;

void vertex() {
	UV = (VERTEX.xz - bounds.xy) / bounds.zw;
}

void fragment() {
	ALBEDO = texture(survey, UV).rgb;
}
