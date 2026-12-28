shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, fog_disabled, shadows_disabled;
uniform float power = 1.;
varying float fall;
void vertex() {
	fall = clamp(.5-VERTEX.y/4.75,0.,1.);
}
void fragment() {
	// Soft in-scatter confined to the air beneath a lit luminaire.
	// No screen copy, depth write, shadow pass or full-screen fog.
	float edge = clamp(dot(NORMAL,VIEW),0.,1.);
	float rim = smoothstep(.10,.76,edge);
	float column = rim*edge*edge*pow(1.-fall,2.65)*smoothstep(0.,.09,fall);
	float camera_fade = smoothstep(.45,2.6,length(VERTEX));
	ALBEDO = vec3(.32,.166,.069);
	ALPHA = column*power*camera_fade;
}
