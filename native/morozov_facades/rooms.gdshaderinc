// Orthographic Cycles back walls, eight rooms in a 4 x 2 sheet.
// The eye ray travels from the reveal into a larger room. Clamp at the
// closest side or ceiling and let the opaque front curtain move separately.
uniform sampler2D room_sheet : source_color, filter_linear_mipmap, repeat_disable;

vec3 interior_at(vec2 aperture, vec2 slope, float seed, float texel_m, float close) {
	float cell = floor(fract(seed*13.73)*8.);
	vec2 tile = vec2(mod(cell,4.),floor(cell*.25));
	vec2 start = (aperture-.5)*vec2(.52,.55)+vec2(.5,.52);
	vec2 ray = -slope*vec2(.35,.42)*close;
	vec2 edge = (.48-sign(ray)*(start-.5))/max(vec2(.0001),abs(ray));
	float back = clamp(min(edge.x,edge.y),0.,1.);
	vec2 hit = clamp(start+ray*back,vec2(.024),vec2(.976));
	// Room extents in the source plates are 3.8 by 3.2 metres.
	vec2 st = (tile+vec2(.05+hit.x*.9,.96-hit.y*.739))*vec2(.25,.5);
	float mip = clamp(log2(max(1.,texel_m*80.)),.3,3.);
	vec3 furniture = textureLod(room_sheet,st,mip).rgb;
	vec3 reveal = vec3(.26,.235,.218)*(.42+.53*back);
	return mix(reveal,furniture,smoothstep(.69,1.,back));
}
