shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Local pane UVs, no screen copy. The interior owner supplies the actual air mass.
uniform float frost : hint_range(0.0,1.0) = 0.0;
uniform float wet : hint_range(0.0,1.0) = 0.0;
uniform float vapour : hint_range(0.0,1.0) = 0.0;
uniform vec3 tint : source_color = vec3(.62,.76,.82);
uniform vec2 size_m = vec2(1.0);
float seed(vec2 p) {
	return fract(sin(dot(p,vec2(31.29,16.43)))*4371.25);
}
void fragment(){
	vec2 p=UV*size_m;
	vec2 edge=min(UV,1.0-UV)*size_m;
	float rim=min(edge.x,edge.y);
	float crystals=seed(floor(p*185.0));
	float ice=frost*(1.0-smoothstep(.014,.14+crystals*.06,rim))*(.48+.42*crystals);
	vec2 q=p*vec2(43.,24.);
	q.y-=TIME*(.36+.45*seed(vec2(floor(q.x),0.)));
	float s=seed(floor(q));
	vec2 d=fract(q)-vec2(.28+s*.44,.5);
	float bead=wet*step(.6,s)*(1.-smoothstep(.055,.149,length(d)));
	float glancing=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	ALBEDO=mix(tint,vec3(.79,.88,.92),ice+bead*.25);
	ROUGHNESS=.095+.34*ice+.21*vapour;
	SPECULAR=.47;
	ALPHA=min(.88,.069+glancing*.29+ice+bead*.41+vapour*.53);
}
