// All three cuts receive the same packed exposure, habitat and vigour.
// No view-space or elapsed-time hash. Coordinates can be in either chart
// near the Noctis transfer. Exclude both projections of the fourth city.
float open_country(vec2 foot) {
	return smoothstep(695.,1080.,min(length(foot-vec2(6125.,3025.)),length(foot-vec2(16125.,25.))));
}
vec3 cone_family(vec3 site, float form, float active_weight) {
	float lean=clamp(.62*site.y+.38*site.z,0.,1.);
	float exposed=clamp((1.-site.x)*.71+.29*form,0.,1.);
	float diameter=mix(.913,1.098,lean)*mix(1.,.91,exposed);
	return mix(vec3(1.),vec3(diameter,.55+.48*site.x, .81+.29*lean),active_weight);
}
vec3 needles_in_shade(vec3 colour, vec3 site, float height, float active_weight){
	vec3 mineral=mix(vec3(.73,.92,1.05),vec3(1.16,1.07,.79),site.y);
	float sky=.65+.41*smoothstep(.04,.81,height);
	return colour*mix(vec3(1.),mineral*sky,active_weight);
}
