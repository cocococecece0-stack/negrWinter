// Same four near-camera arcade footprints and the stop as the coastal shower.
// A short feather accounts for spray along an exposed curb.
uniform vec4 covered_walks[4];
uniform vec4 stop_roof;
float lip_exposure(vec2 p, vec4 rect) {
	if (rect.z<=0.) return 1.;
	vec2 d = abs(p-rect.xy)-rect.zw;
	return smoothstep(-.09,.25,max(d.x,d.y));
}
float coastal_film(vec3 site, float film) {
	if (film<=.001 || site.x<6500. || site.x>10000. || site.y>5.) return film;
	float open_air = lip_exposure(site.xz,stop_roof);
	for (int i=0; i<4; i++) open_air *= lip_exposure(site.xz,covered_walks[i]);
	if (abs(site.z)<230.) open_air *= smoothstep(1.81,2.2,abs(site.x-7990.));
	return open_air*film;
}
