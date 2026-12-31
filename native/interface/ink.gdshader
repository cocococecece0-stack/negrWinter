shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform float metres;
varying float scale;

void vertex() {
	float rail = step(.8,COLOR.r);
	float major = 1.0-step(.2,COLOR.r);
	scale = max(metres,.1);
	float half_width = max(COLOR.b*16.,scale*(1.02+.58*major+.18*rail));
	VERTEX.xz += NORMAL.xz * UV.x * half_width;
}
void fragment() {
	float rail = step(.8,COLOR.r);
	float major = 1.-step(.2,COLOR.r);
	float bridge = smoothstep(.4,.6,COLOR.g);
	float edge = abs(UV.x);
	float tick = fract(UV.y/max(scale*7.5,7.5));
	float sleeper = step(.5,tick);
	// Muted physical network; bright champagne is reserved for the selected
	// live GPS line in the interface. Keep bridge piers and rail ties legible.
	vec3 ink = mix(vec3(.49,.55,.55),vec3(.78,.73,.61),major);
	float dash = step(.54,fract(UV.y/9.))*(1.-smoothstep(.02,.09,edge));
	ink = mix(ink,vec3(.12,.1,.06),dash*(1.-smoothstep(.25,1.2,metres)));
	// Deck, curb, and regular cross beams distinguish a bridge without hue.
	ink = mix(ink, mix(vec3(.72,.60,.44),vec3(.96,.86,.68),step(.87,tick)),bridge);
	vec3 border = mix(vec3(.009,.023,.042),vec3(.97,.77,.37),bridge*step(.66,edge)*step(edge,.85));
	ink = mix(ink,mix(vec3(.008,.022,.04),vec3(.86,.94,1.),sleeper),rail);
	ALBEDO = mix(ink,border,smoothstep(.41,.68,edge));
	ALPHA = 1.-smoothstep(.81,1.,edge);
}
