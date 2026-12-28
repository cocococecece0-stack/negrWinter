// Sixteen rectilinear projections of CC0 panoramas. Negative keys select
// shops, positive keys select residential interiors. No screen-space copy.
uniform sampler2DArray room_sheet : source_color, filter_linear_mipmap, repeat_disable;
vec3 interior_at(vec2 aperture, vec2 slope, float seed, float texel_m, float close) {
	float id = (seed<0. ? 0. : 8.)+floor(fract(abs(seed)*13.73)*8.);
	vec2 start = (aperture-.5)*vec2(.77,.658)+vec2(.5,.49);
	vec2 ray = -slope*vec2(.26,.31)*close;
	vec2 edge = (.485-sign(ray)*(start-.5))/max(vec2(.0001),abs(ray));
	float back = clamp(min(edge.x,edge.y),0.,1.);
	vec2 hit = clamp(start+ray*back,vec2(.015),vec2(.985));
	float mip = clamp(log2(max(1.,texel_m*171.)),.3,5.);
	vec3 room = textureLod(room_sheet,vec3(hit.x,1.-hit.y,id),mip).rgb;
	vec3 reveal = vec3(.078,.062,.052)*(.44+.56*back);
	return mix(reveal,room,smoothstep(.51,1.,back));
}
