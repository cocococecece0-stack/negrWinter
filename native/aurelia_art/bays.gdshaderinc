// The road, skyline and detailed lots share one office occupancy model.
// Adjacent lights belong to the same suite except at a partition.
float lot_hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
vec3 tenancy(vec2 cell, float seed, float dark) {
	float suite = lot_hash(vec2(floor((cell.x+mod(cell.y,2.))*.33334),cell.y)+seed*51.);
	float occupant = lot_hash(cell+seed*87.);
	// Entire office floors close at different hours. Keep a few desks lit.
	float floor_use = lot_hash(vec2(seed,cell.y));
	// Most offices close after dark. Floor activity and suite partition
    // agree along near facade and reflected far shell. Fade as dusk falls.
    float activity = suite*.36+occupant*.14+floor_use*.50;
    float active_room = smoothstep(.57-.055*dark,.69-.055*dark,activity);
    active_room *= mix(.57,1.,smoothstep(.23,.7,floor_use));
	vec3 lamp = mix(vec3(1.,.68,.38),vec3(.65,.83,1.),step(.69,fract(31.*suite)));
	return lamp*active_room*(.23+.64*fract(occupant*17.));
}

// Same office module on close envelopes, simplified shells and both planar
// reflection paths. Integral corners keep the rhythm fixed when the eye moves.
float office_style(vec2 tile, vec2 corner) {
	return mod(tile.x*5.+tile.y*3.+corner.x+2.*corner.y,4.);
}
float office_bays(float district, float style) {
	float basic = district==0. ? 11. : district==1. ? 8. : district==2. ? 9. : 13.;
	return basic + (style==0. ? -2. : style==1. ? 0. : style==2. ? 1. : -1.);
}
float reflected_bays(vec2 tile, vec2 corner) {
	return office_bays(step(2.,tile.x)+2.*step(2.,tile.y),office_style(tile,corner));
}
