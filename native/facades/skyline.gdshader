shader_type spatial;
render_mode unshaded;
#include "res://native/facades/plan.gdshaderinc"

#include "res://native/environment/conditions.gdshaderinc"
uniform float rain = 0.;
uniform sampler2DArray rooms : source_color, repeat_disable, filter_linear_mipmap;
// Share the near interiors. Filter the same apertures down
// to their mean coverage when a window becomes smaller than a pixel.
void fragment() {
	vec2 footprint = max(vec2(.006),fwidth(bay)*.63);
	vec2 local = abs(fract(bay)-vec2(.5,.536));
	vec2 window = 1.-smoothstep(opening-footprint,opening+footprint,local);
	vec2 light = residents(floor(bay),facing_id);
	float resolve = 1.-smoothstep(.32,1.,max(footprint.x,footprint.y));
	float area = mix(4.*opening.x*opening.y,window.x*window.y,resolve);
	area *= (1.-abs(outward.y))*.88;
	vec3 reflected = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	vec3 sky = mix(horizon,zenith,smoothstep(.02,.73,reflected.y));
	vec3 pane = mix(vec3(.018,.038,.049),sky*.305,smoothstep(-.64,.38,reflected.y));
	vec3 masonry = district_colour(plan,lot);
	if(abs(outward.y)>.5) masonry = vec3(.115,.143,.146);
	if(opening.x==0.) masonry = vec3(.079,.095,.109);
	float aspect = clamp(dot(outward,vec3(-.23,.37,.17))+.54,.22,.9);
	// Keep a coherent run of rooms along each office or workshop floor
	// when the near timber bays collapse to their projected apertures.
	float row = fract(floor(bay.y)*.618+lot*13.);
	float lintel = (1.-smoothstep(.034,.12,abs(fract(bay.y)-.91)))*resolve;
	masonry *= (1.-.24*lintel)*mix(.92,1.056,row);
	vec3 glow = lamp_tint(light.y)*mix(.275,light.x,resolve)*(.68+.36*row);
	if (resolve>.08 && light.x>.025 && night && area>.01) {
		float layer = 8.+floor(7.99*fract(light.y*7.14+lot));
		vec2 st = (fract(bay)-vec2(.5,.536))*vec2(.412,-.386)/max(opening,vec2(.06))+.5;
		vec3 room = textureLod(rooms,vec3(st,layer),clamp(log2(max(1.,512.*max(footprint.x,footprint.y))),0.,9.)).rgb;
		glow *= mix(vec3(1.),.28+1.84*room,resolve);
	}
	vec3 glass = night ? pane*.22+glow*.43 : pane+glow*.018;
	vec3 wall = masonry * (1.-world_film.y*(.094+.016*rain)) * (night ? vec3(.032,.047,.071) : vec3(aspect));
	ALBEDO = mix(wall,glass,area);
}
