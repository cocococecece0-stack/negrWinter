shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://native/environment/conditions.gdshaderinc"
varying vec3 site;
varying flat float coverage;
void vertex() {
	float seed = fract(float(INSTANCE_ID)*.75487766);
	vec3 p = MODEL_MATRIX[3].xyz;
	float d = length(p-CAMERA_POSITION_WORLD);
	float span = max(.008,d*.0029);
	vec3 fall = vec3(-world_wind.x*.031,1.,-world_wind.y*.031);
	site = p + INV_VIEW_MATRIX[0].xyz*VERTEX.x*span + fall*VERTEX.y*(.12+seed*.13);
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(site,1.);
	coverage = (.0029+.0022*seed)/span*smoothstep(3.18,4.57,d)*(1.-smoothstep(9.,16.,d));
}
void fragment() {
	float side = abs(mod(site.x+50.,100.)-50.);
	if (site.y<-.09) discard;
	if (abs(site.x)<1.55 && site.z>-6.45 && site.z<-1.95 && site.y<2.78) discard;
	if (abs(site.x)<2.35 && site.z>1.45 && site.z<7.9 && site.y<13.25) discard;
	if (site.x<6500. && abs(side-15.)<4. && (abs(site.z+4.)<3.5 || abs(site.z-5.)<3.5) && site.y<6.) discard;
	if (site.x>15000. && side<12.5 && abs(site.z-89.)<10. && site.y<8.25) discard;
	if (site.x>15000. && abs(side-19.)<2.54 && abs(site.z-86.)<11.2 && abs(mod(site.z-78.+4.,8.)-4.)<3.2 && site.y<4.2) discard;
	vec2 edge = abs(2.*UV-1.);
	ALBEDO = site.x>15000. ? vec3(.23,.31,.42) : vec3(.53,.61,.67);
	ALPHA = coverage*(1.-smoothstep(.04,1.,edge.x))*(1.-smoothstep(.31,1.,edge.y));
}
