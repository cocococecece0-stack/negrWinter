shader_type spatial;
#include "res://native/environment/conditions.gdshaderinc"
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
#include "res://native/xinhai_surfaces/shelter.gdshaderinc"
uniform vec2 boat = vec2(-100.,0.);
uniform float train_z = 32.;
uniform vec3 streak_color : source_color = vec3(0.65, 0.73, 0.82);
varying vec3 world;
varying flat float opacity;
void vertex() {
	// Keep drop size constant over its life. A 12-18 m/s drop with
	// a short exposure spans 10-21 cm. Widen the far footprint for
	// sampling and reduce coverage in proportion to its apparent width.
	float id = float(INSTANCE_ID);
	vec3 seed = fract((id+7.)*vec3(.6180339,.7548776,.5698403));
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin,CAMERA_POSITION_WORLD);
	float diameter = mix(.005,.014,seed.x*seed.x);
	float span = max(diameter,d*.0039);
	float speed = mix(.49,.99,seed.y);
	vec3 fall = vec3(-world_wind.x*.0293,1.,-world_wind.y*.0293)+vec3(seed.z-.5,0.,seed.x-.5)*.095;
	vec3 width = INV_VIEW_MATRIX[0].xyz*VERTEX.x*(span/.027);
	world = origin + width + fall*VERTEX.y*speed;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
	opacity = (.42+.33*seed.y)*(diameter/span)*smoothstep(3.18,4.57,d)*(1.-smoothstep(10.,16.,d));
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
	if (cell.x==0. && cell.y==-3.) {
		vec2 q = abs(local+vec2(20.,0.));
		if (y<5.12 && all(lessThan(q,vec2(7.06,7.305)))) discard;
		if (y<3.94 && all(lessThan(abs(q-vec2(12.,7.)),vec2(3.01,2.45)))) discard;
		if (y<1.035 && abs(local.x-32.)<7. && abs(b.y-6.)<2.) discard;
		if (y<.791 && abs(b.y-7.)<1.7 && q.x<14.4 && abs(mod(q.x+3.,6.)-3.)<2.4) discard;
	}
	if (cell.x==0. && cell.y==3. && y<6.86 && xh_yard_exposure(local)<.5) discard;
	if (y<12. && xh_stop_exposure(p)<.5) discard;
	if (y<7.76 && abs(abs(p.x-8.)-1.)<.22) discard;
	ALBEDO = streak_color;
	vec2 edge = abs(UV*2.-1.);
	float taper = mix(.39,1.,smoothstep(.05,.92,UV.y));
	float trail = (1.-smoothstep(.03,taper,edge.x))*(1.-smoothstep(.34,1.,edge.y));
	ALPHA = opacity*trail;
}
