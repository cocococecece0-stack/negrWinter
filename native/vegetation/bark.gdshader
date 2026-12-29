shader_type spatial;
#include "res://native/vegetation/wind.gdshaderinc"
uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool winter = false;
uniform bool sapling = false;
varying float height;

void vertex() {
	height = VERTEX.y;
	float weight = branch_flex(VERTEX);
	// Scale stiffness in metres. Main stems and root flares stay fixed.
	float flex = sapling ? .086 : (winter ? .045 : .11);
	VERTEX = bend_species(VERTEX,MODEL_MATRIX,weight*flex,weight*(sapling ? .14 : .032),
		winter && !sapling ? FIR_RESPONSE : TREE_RESPONSE);
}

void fragment() {
	vec3 c = texture(wood,UV).rgb;
	vec3 orm = texture(arm,UV).rgb;
	float wet = flora_weather.x;
	float cap = 0.;
	if (winter) {
		float top = dot(NORMAL,VIEW_MATRIX[1].xyz);
		c *= vec3(.64,.73,.79);
		cap = smoothstep(.47,.93,top+.23*(orm.g-.5))*(.58+.24*flora_weather.y);
	}
	ALBEDO = mix(c*(1.-.26*wet),vec3(.57,.64,.69),cap);
	AO = orm.r*(.71+.29*smoothstep(0.,.63,height));
	ROUGHNESS = mix(orm.g*(1.-.32*wet),.94,cap);
	NORMAL_MAP = texture(relief,UV).rgb;
	NORMAL_MAP_DEPTH = (winter ? 1.16 : 1.)*(1.-.57*cap);
}
