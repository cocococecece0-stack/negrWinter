uniform sampler2D fixture_diff : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D fixture_nor_gl : hint_normal,filter_linear_mipmap,repeat_disable;
uniform sampler2D fixture_arm : filter_linear_mipmap,repeat_disable;

void fixture(vec2 packed_uv,float rain,out vec3 base,out vec3 n,out float shade,out float rough,out float metal){
	vec2 uv = vec2(-1.-packed_uv.x,packed_uv.y);
	vec3 arm = texture(fixture_arm,uv).rgb;
	n = texture(fixture_nor_gl,uv).rgb;
	base = texture(fixture_diff,uv).rgb*(1.-.16*rain);
	shade = arm.r;
	rough = clamp(arm.g*(1.-.21*rain),.18,.96);
	metal = arm.b;
}
