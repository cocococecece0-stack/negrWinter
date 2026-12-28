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
	float rim = smoothstep(.36,.92,edge);
	// MSAA can extrapolate the bottom ring beyond 1. Clamp at the sample
	// before fractional powers to prevent invalid HDR values entering bloom.
	float drop = clamp(fall,0.,1.);
	float column = rim*pow(edge,3.9)*pow(1.-drop,3.06)*smoothstep(0.,.077,drop);
	float camera_fade = smoothstep(.45,2.6,length(VERTEX));
	ALBEDO = vec3(.67,.318,.108);
	ALPHA = column*power*camera_fade;
}
