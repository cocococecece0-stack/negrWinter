shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float heat=1.;
void fragment(){
	float h=1.-UV.y;
	float w=UV.x-.5+.089*sin(h*7.-TIME*2.3)+.067*h*cos(h*10.+TIME*1.6);
	float plume=exp(-w*w/(.002+.035*h));
	float pulse=.62+.38*cos(TIME*2.7-h*13.);
	ALBEDO=vec3(.94,.84,.71);
	ALPHA=.24*heat*plume*pulse*smoothstep(.01,.11,h)*(1.-smoothstep(.16,.97,h));
}
