shader_type spatial;
render_mode cull_disabled;
#include "res://native/vegetation/wind.gdshaderinc"
uniform vec4 blade_response = vec4(.9,1.56,.27,.089);
uniform float yield_metres = .127;
varying float blade;

void vertex() {
	// Growth coordinate is arc length, including the drooping blade tips.
	blade = UV.y;
	float scale = min(1.22,length(MODEL_MATRIX[1].xyz));
	float weight = blade*blade*scale;
	VERTEX = bend_species(VERTEX,MODEL_MATRIX,yield_metres*weight,.18*weight,blade_response);
}

void fragment() {
	vec3 base = COLOR.rgb;
	float wet = flora_weather.x;
	float frost = flora_weather.y*smoothstep(.38,.96,blade);
	ALBEDO = mix(base*(1.-.16*wet),vec3(.67,.72,.74),.56*frost);
	NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL)+VIEW_MATRIX[1].xyz*.33);
	ROUGHNESS = .86-.32*wet-.085*blade;
	AO = .44+.56*smoothstep(0.,.67,blade);
	BACKLIGHT = base*.28*blade;
}
