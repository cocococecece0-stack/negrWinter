// Metric, world-locked annotation hierarchy. District origins come from the
// same parcel records as the gameplay map. Never change X/Z or picking.
uniform vec2 north_centres[8];
float quarter(vec2 plan) {
	float d2 = 1.0e20;
	for (int j=0;j<8;j++) {
		vec2 v=(plan-north_centres[j])*vec2(1.0,1.12);
		d2=min(d2,dot(v,v));
	}
	return 1.-smoothstep(270.,1140.,sqrt(d2));
}
