shader_type spatial;
#include "res://native/environment/conditions.gdshaderinc"
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
// Roof footprints use world XZ. Clip only the sheltered streaks, so the
// player can still see rain beyond the doorway from inside the gallery.
uniform vec4 roofs[4];
uniform vec4 shelter;
uniform vec4 coach;
uniform vec3 streak_color : source_color = vec3(0.65, 0.73, 0.82);
varying vec3 world;
varying flat float opacity;
void vertex() {
	// The width faces the viewer while the long axis follows the wind.
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin,CAMERA_POSITION_WORLD);
	float seed = fract((float(INSTANCE_ID)+.5)*.75487766);
	float width_m = mix(.006,.014,seed*seed);
	float span = max(width_m,d*.0032);
	vec3 width = INV_VIEW_MATRIX[0].xyz*VERTEX.x*(span/.027);
	world = origin + width + vec3(-world_wind.x*.0293,1.,-world_wind.y*.0293)*VERTEX.y*(.54+.49*seed);
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
	opacity = (.51+.21*seed)*(width_m/span)*smoothstep(3.18,4.57,d)*(1.-smoothstep(9.,17.,d));
}
void fragment() {
	if (world.y < -0.085) discard;
	if (world.y>8.35 && world.y<11.62 && all(lessThan(abs(world.xz-coach.xy),coach.zw))) discard;
	if (world.y<8.14 && abs(world.x-7990.)<2.01 && abs(world.z)<230.) discard;
	if (world.y<11.85 && abs(world.x-7986.75)<1.28 && abs(world.z-26.)<9.9) discard;
	if (world.y<3.51 && abs(world.x-7989.)<3.25 && abs(world.z-26.)<3.25) discard;
	if (world.y < 3.11 && all(lessThan(abs(world.xz-shelter.xy),shelter.zw))) discard;
	if (world.y < 5.0) {
		for (int i = 0; i < 4; i++) {
			if (all(lessThan(abs(world.xz - roofs[i].xy), roofs[i].zw))) discard;
		}
	}
	ALBEDO = streak_color;
	vec2 edge = abs(UV*2.-1.);
	ALPHA = opacity*(1.-smoothstep(.04,1.,edge.x))*(1.-smoothstep(.24,1.,edge.y));
}
