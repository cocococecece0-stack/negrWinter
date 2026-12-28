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
	float active_room = step(.745-dark*.213,suite*.72+.28*occupant);
	vec3 lamp = mix(vec3(1.,.508,.196),vec3(.586,.818,1.),step(.69,fract(31.*suite)));
	return lamp*active_room*(.49+.51*fract(occupant*17.));
}
