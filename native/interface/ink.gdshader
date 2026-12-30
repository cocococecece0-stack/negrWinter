shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform float metres;
varying vec2 stroke;
varying float scale;

void vertex() {
	float rail = step(.8,COLOR.r);
	float major = 1.0-step(.2,COLOR.r);
	scale = max(metres,.1);
	float half_width = max(COLOR.b * 16., scale*(1.28+.68*major+.18*rail));
	VERTEX.xz += NORMAL.xz * UV.x * half_width;
	stroke = vec2(abs(UV.x),UV.y);
}
void fragment() {
	float rail = step(.8,COLOR.r);
	float major = 1.0-step(.2,COLOR.r);
	float bridge = smoothstep(.15,.8,COLOR.g);
	float edge = abs(UV.x);
	float sleeper = step(.48,fract(stroke.y/max(scale*7.,8.)));
	vec3 ink = mix(vec3(.68,.64,.48),vec3(1.,.88,.58),major);
	ink = mix(ink,vec3(1.,.48,.13),bridge);
	ink = mix(ink,mix(vec3(.034,.058,.083),vec3(.92,.96,1.),sleeper),rail);
	ALBEDO = mix(ink, vec3(.013,.031,.044), smoothstep(.48,.72,edge));
	ALPHA = 1.-smoothstep(.77,1.,edge);
}
