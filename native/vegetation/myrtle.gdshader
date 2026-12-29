shader_type spatial;
render_mode cull_disabled;
#include "res://native/vegetation/wind.gdshaderinc"

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D surface : filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
varying float exposure;

void vertex() {
	exposure = smoothstep(.025,1.18,VERTEX.y);
	float flex = exposure*(.62+.38*smoothstep(.04,.45,length(VERTEX.xz)));
	VERTEX = bend_species(VERTEX,MODEL_MATRIX,.13*flex,.21*flex,SHRUB_RESPONSE);
}

void fragment() {
	vec4 scan = texture(leaves,UV);
	ALPHA = scan.a;
	ALPHA_SCISSOR_THRESHOLD = .38;
	vec3 orm = texture(surface,UV).rgb;
	float wet = flora_weather.x*exposure;
	ALBEDO = scan.rgb*(1.-.13*wet);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	NORMAL_MAP = texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH = 1.-smoothstep(9.,28.,length(VERTEX));
	ROUGHNESS = mix(orm.g,.26,wet*.58);
	AO = orm.r*(.77+.23*exposure);
	BACKLIGHT = vec3(.105,.155,.037);
}
