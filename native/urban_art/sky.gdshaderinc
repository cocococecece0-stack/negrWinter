// Analytic pixel coverage after the individual winter glazing fades.
// Average each strip over the pixel footprint even on oblique elevations.
float opening_coverage(float u, float span, float half_size) {
	float w = max(.0001,span);
	float d = abs(fract(u)-.5);
	return mix(1.-smoothstep(half_size-.5*w,half_size+.5*w,d),2.*half_size,smoothstep(.34,.92,w));
}
vec2 urban_bands(vec2 bay, vec2 footprint, vec2 half_size) {
	float vertical = opening_coverage(bay.y-.01,footprint.y,half_size.y);
	float horizontal = opening_coverage(bay.x,footprint.x,half_size.x);
	return vec2(vertical*horizontal,vertical);
}
