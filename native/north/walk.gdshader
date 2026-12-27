shader_type spatial;
uniform sampler2D snow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D salt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D salt_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D salt_arm : filter_linear_mipmap, repeat_enable;

void fragment(){
	vec2 uv = UV*.5;
	vec3 a = texture(snow,uv).rgb;
	vec3 b = texture(salt,uv).rgb;
	vec3 arm = texture(snow_arm,uv).rgb;
	vec3 wear = texture(salt_arm,uv).rgb;
	float path = min(abs(abs(UV.x)-9.05),min(abs(UV.y-35.),abs(UV.y-71.))+.031*abs(abs(UV.x)-13.));
	float traffic = 1.-smoothstep(.31,1.53,path+1.8*(arm.g-.6)+.16*sin(UV.y*2.));
	float slush = max(traffic*.74,1.-smoothstep(.1,1.05,abs(UV.x)-7.));
	slush = clamp(slush*(.56+wear.g),0.,1.);
	float ice = smoothstep(.66,.97,slush)*(1.-smoothstep(.35,.71,wear.g));
	ALBEDO = mix(a*vec3(1.06,1.11,1.16),b*vec3(.94,.83,.71),slush)*COLOR.r;
	ROUGHNESS = mix(max(.63,arm.g),max(.31,wear.g*.78),slush)-.12*ice;
	AO = mix(arm.r,wear.r,slush);
	NORMAL_MAP = mix(texture(snow_n,uv).rgb,texture(salt_n,uv).rgb,slush);
	NORMAL_MAP_DEPTH = .58;
}
