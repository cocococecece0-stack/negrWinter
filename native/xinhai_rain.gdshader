shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
uniform vec2 boat = vec2(-100.,0.);
uniform float train_z = 32.;
uniform vec3 streak_color : source_color = vec3(0.65, 0.73, 0.82);
varying vec3 world;
varying flat float opacity;
void vertex() {
	// The width faces the viewer while the long axis follows the wind.
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin,CAMERA_POSITION_WORLD);
	vec3 width = INV_VIEW_MATRIX[0].xyz*VERTEX.x;
	world = origin + width + vec3(-.14,1.,-.05)*VERTEX.y;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
	opacity = (.29+.22*fract(dot(origin.xz,vec2(.281,.613))))*smoothstep(1.15,3.4,d)*(1.-smoothstep(9.,17.,d));
}
void fragment() {
	vec2 p = world.xz-vec2(12000.,0.);
	vec2 cell = floor(p*.01+.5);
	vec2 local = p-100.*cell;
	vec2 b = abs(local);
	bool canal = cell.y==0.;
	float y = world.y;
	if (y < (canal && b.y<10. ? -.64 : -.085)) discard;
	if (y<11.05 && abs(p.x-8.)<1.62 && abs(p.y-train_z)<5.) discard;
	if (canal) {
		if (y<2.84 && all(lessThan(abs(world.xz-boat),vec2(2.19,2.07)))) discard;
		if (y<0. && b.x<4.) discard;
		if (y<5.95 && abs(b.x-26.)<13. && b.y>23. && b.y<45.) discard;
		if (y<5.1 && b.x<5.6 && abs(b.y-18.)<2.5) discard;
		if (y<3.34 && abs(local.x-26.)<2.92 && abs(b.y-11.93)<1.46 && cell.x>=-1. && cell.x<=2.) discard;
		float porch = abs(local.y-20.*(1.-2.*mod(cell.x,2.)));
		if (y<3.53 && abs(local.x+26.)<10. && porch<2.) discard;
		if (y<6.7 && abs(local.x+19.9)<4.3 && porch<2.16) discard;
	}
	float stop = min(abs(p.y-32.),abs(abs(p.y)-300.));
	if (y<12. && abs(p.x-8.)<5.5 && stop<6.6) discard;
	if (y<7.76 && abs(abs(p.x-8.)-1.)<.22) discard;
	ALBEDO = streak_color;
	vec2 edge = abs(UV*2.-1.);
	ALPHA = opacity*(1.-smoothstep(.04,1.,edge.x))*(1.-smoothstep(.24,1.,edge.y));
}
