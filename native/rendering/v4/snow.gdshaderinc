// Ice forms preferentially on the compact track, not on every grey wall.
float rv_cover = max(SnowCover,rv_air.z);
float rv_white = smoothstep(.215,.61,dot(ALBEDO,vec3(.26,.66,.08)));
float rv_powder = rv_top*rv_cover*rv_white;
float rv_crust = rv_ice*rv_top*(1.-.91*rv_powder)*rv_open;
ROUGHNESS=mix(ROUGHNESS,.83+.115*rv_grit,rv_powder);
ROUGHNESS=mix(ROUGHNESS,.215+.17*rv_grit,rv_crust);
ALBEDO*=mix(vec3(1.),vec3(.915,.955,.984),rv_powder);
// Compress only the shoulder of high, upward-facing drift albedo.
 // The old hard min clipped every channel to a flat plate. Preserve the
 // residual variation from the genuine tread/pressure maps under light.
if (rv_powder>.001 && frost>0. && top>.5) {
	float snow_y=dot(ALBEDO,vec3(.2126,.7152,.0722));
	float shoulder=max(0.,snow_y-.45);
	float retained=.45+shoulder/(1.+1.7*shoulder);
	float shelter=smoothstep(.48,.95,AO);
	vec3 porous=mix(vec3(.892,.923,.965),vec3(.98,.985,.991),shelter);
	ALBEDO*=mix(vec3(1.),porous*min(1.,retained/max(.001,snow_y)),rv_powder);
}
vec3 rv_slope=normalize(rv_n+vec3(NORMAL_MAP.x-.5,0.,NORMAL_MAP.y-.5)*.35);
vec3 rv_reflect=reflect(mat3(INV_VIEW_MATRIX)*(-VIEW),rv_slope);
float rv_glint=smoothstep(.986,.999,clamp(dot(rv_reflect,rv_sun),0.,1.));
SPECULAR+=rv_glint*rv_powder*rv_near*(1.-CityLightPhase)*.132;

// Compacted hollows retain the icy sky. Snow grains break up that image.
if(rv_crust*rv_near>.012 && rv_reflect.y>.015) {
	vec3 sheen=rv_cloud_return(rv_p,rv_reflect,.24+.24*rv_grit);
	float glaze=rv_crust*rv_near*(1.-.61*rv_grit);
	RADIANCE=mix(RADIANCE,vec4(sheen*.74,.63),glaze);
	ROUGHNESS=mix(ROUGHNESS,.125+.081*rv_grit,glaze);
}
