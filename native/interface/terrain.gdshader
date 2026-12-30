shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D survey : source_color, filter_linear_mipmap, repeat_disable;
uniform bool base_only = false;
uniform vec4 bounds;
uniform vec4 inset;
uniform float metres;
varying vec2 plan;
varying float lane;
varying float canal;

void vertex() {
	plan = VERTEX.xz;
	UV = (plan - bounds.xy) / bounds.zw;
	// Authored road / canal faces in relief.res (linear vertex colours).
	lane = 1.0-step(.012,distance(COLOR.rgb,vec3(.0802,.1095,.1170)));
	canal = 1.0-step(.011,distance(COLOR.rgb,vec3(.0097,.0782,.1248)));
}

void fragment() {
	if (plan.x>inset.x && plan.y>inset.y && plan.x<inset.z && plan.y<inset.w) {
		discard;
	}
	vec3 base = base_only ? COLOR.rgb : texture(survey, UV).rgb;
	// Resolve surveyed roads once they are several screen pixels wide.
	float near_ink = 1.-smoothstep(1.6,6.,metres);
	base = mix(base,vec3(.023,.046,.072),near_ink*lane);
	base = mix(base,vec3(.013,.071,.113),near_ink*canal);
	vec2 margin = min(UV,1.-UV);
	float edge = smoothstep(0.,.027,min(margin.x,margin.y));
	ALBEDO = mix(vec3(.0044,.016,.031),base,mix(1.,edge,smoothstep(4.,16.,metres)));
}
