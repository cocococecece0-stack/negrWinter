// Response of porous solids, waxed timber, oxidised iron and textiles.
// Exposure is zero inside a workshop, under a market sail or in a deep reveal.
float noctis_rain(vec3 coord) {
	float x = abs(mod(coord.x+50.,100.)-50.);
	if (coord.y<8.1 && x<11.7 && abs(coord.z-89.)<9.18) return 0.;
	if (coord.y<4.1 && abs(x-19.)<2.53 && abs(coord.z-86.)<11.2 && abs(mod(coord.z-74.,8.)-4.)<3.2) return 0.;
	return world_film.y;
}
void weather_finish(float category, float film, vec3 normal, inout vec3 pigment, inout vec3 orm) {
	if (category==2. || category==3. || category==12. || category>=13. || film<.002) return;
	float windward = clamp(-dot(normal.xz,world_wind)*.054,0.,.54);
	float deposit = film*clamp(normal.y+.16+windward,0.,1.);
	bool wood = category==7. || category==8.;
	bool cloth = category==10.;
	float porous = cloth ? .39 : (wood ? .28 : .23*(1.-orm.b));
	pigment *= 1.-deposit*(porous+.068*(1.-orm.r));
	float satin = cloth ? .62 : (wood ? .31 : mix(.48,.19,orm.b));
	orm.g = mix(orm.g,min(orm.g,satin),deposit);
}
