shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D detail : hint_normal, repeat_enable, filter_linear_mipmap;
void fragment(){
	vec2 p=UV-.5;
	float r=length(p*vec2(1.,.77));
	vec2 v=texture(detail,UV*1.52+vec2(-TIME*.093,TIME*.038)).rg-.5;
	float wave=.5+.5*sin((r+v.x*.025)*61.-TIME*2.6);
	float rim=1.-smoothstep(.123,.374,r+v.g*.075);
	ALBEDO=vec3(.48,.58,.59);
	ROUGHNESS=.57;
	ALPHA=rim*(.13+.43*wave)*smoothstep(-.26,.29,v.r+v.g+.07);
}
