shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

// Two-sided leaf cards. Keep the original tint, cutout and transmitted
// light, without a glossy reflection lobe on these distant matte crowns.
uniform sampler2D foliage : source_color, filter_linear_mipmap, repeat_enable;

#include "res://native/vegetation/wind.gdshaderinc"
uniform float cutoff = .36;
uniform bool small_plant = false;

void vertex() {
	float weight = small_plant ? smoothstep(.035,.86,VERTEX.y) :
		smoothstep(.6,6.,VERTEX.y)*smoothstep(.1,1.2,length(VERTEX.xz));
	VERTEX = bend_species(VERTEX,MODEL_MATRIX,weight*(small_plant ? .105 : .095)+(small_plant ? 0. : .11*branch_flex(VERTEX)),weight*.17,small_plant ? SHRUB_RESPONSE : TREE_RESPONSE);
}

void fragment() {
	vec4 leaf = texture(foliage, UV) * COLOR;
	ALBEDO = leaf.rgb*(1.-.12*flora_weather.x);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = .79-.25*flora_weather.x;
	SPECULAR = 0.0;
	BACKLIGHT = vec3(0.17, 0.21, 0.08);
}
