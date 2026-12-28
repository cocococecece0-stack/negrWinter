shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,shadows_disabled;
void fragment() {
	vec2 p = (UV-.5)*vec2(2.83,5.48);
	float toe = length(vec2(abs(p.x)-.83,min(abs(p.y-1.28),abs(p.y+1.35))));
	float cabin = 1.-smoothstep(-.29,.48,length(max(abs(p)-vec2(.87,2.),vec2(0.))));
	ALBEDO = vec3(.004,.006,.009);
	ALPHA = max(.58*cabin,.79*(1.-smoothstep(.084,.277,toe)));
}
