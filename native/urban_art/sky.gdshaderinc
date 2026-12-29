// Analytic pixel coverage after the individual winter glazing fades.
// Average each strip over the pixel footprint even on oblique elevations.
float opening_coverage(float u, float span, float half_size) {
	float w = max(.0001,span);
	float d = abs(fract(u)-.5);
	return mix(1.-smoothstep(half_size-.5*w,half_size+.5*w,d),2.*half_size,smoothstep(.34,.92,w));
}
vec2 urban_bands(vec2 bay, vec2 footprint, bool works, bool office) {
	float vertical = opening_coverage(bay.y-(works ? .18 : .01),footprint.y,works ? .135 : .269);
	float horizontal = opening_coverage(bay.x,footprint.x,works ? .433 : (office ? .388 : .311));
	return vec2(vertical*horizontal,vertical);
}
