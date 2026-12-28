shader_type spatial;
render_mode unshaded;
#include "res://native/facades/plan.gdshaderinc"

// The distant batch has no texture bindings. Filter the same apertures down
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
	vec3 glow = lamp_tint(light.y)*mix(.32,light.x,resolve);
	vec3 glass = night ? pane*.22+glow*.43 : pane+glow*.018;
	vec3 wall = masonry * (night ? vec3(.032,.047,.071) : vec3(aspect));
	ALBEDO = mix(wall,glass,area);
}
