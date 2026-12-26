shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D alloy : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform float wind;
uniform float flare;

void vertex() {
	if (COLOR.a > .95) {
		float a = UV.y;
		VERTEX.x += a*.113*sin(TIME*3.2-7.0*a);
		VERTEX.z += a*(wind*.61+.091*cos(12.*a-TIME*3.7));
		VERTEX.y += a*(wind*.86+.048*sin(TIME*3.9-8.*a));
	}
}
void fragment() {
	vec2 uv = UV*vec2(.82,1.31);
	bool metal = COLOR.a > .23 && COLOR.a < .68;
	bool gem = COLOR.a > .70 && COLOR.a < .95;
	ALBEDO = COLOR.rgb;
	if (metal) {
		float r = texture(patina,uv).r;
		ALBEDO *= .92+.08*r;
		METALLIC = .76;
		ROUGHNESS = .22+.31*r;
		NORMAL_MAP = texture(alloy,uv).rgb;
		NORMAL_MAP_DEPTH = .17;
	} else if (gem) {
		METALLIC = .16;
		ROUGHNESS = .19;
		EMISSION = COLOR.rgb*(1.35+flare*2.3);
	} else {
		vec3 fiber = texture(weave,uv).rgb;
		float luma = dot(fiber,vec3(.2126,.7152,.0722));
		ALBEDO *= .78+.48*luma;
		ROUGHNESS = .76+.12*luma;
		NORMAL_MAP = texture(grain,uv).rgb;
		NORMAL_MAP_DEPTH = .42;
		RIM=.22; RIM_TINT=.64;
	}
}
