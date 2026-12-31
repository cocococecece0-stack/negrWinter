shader_type spatial;
render_mode unshaded,cull_back,depth_draw_never,blend_mix;
void fragment(){
	// Thin cover-glass reflection. Keeps all apps legible and never samples
	// the world or demands another reflection-camera pass.
	float diagonal=1.-smoothstep(.195,.225,UV.x+UV.y*.48);
	float edge=1.-smoothstep(.0,.028,min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)));
	ALBEDO=vec3(.57,.69,.75);
	ALPHA=.015+.042*diagonal+.022*edge;
}
