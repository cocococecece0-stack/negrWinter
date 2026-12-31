// Ice forms preferentially on the compact track, not on every grey wall.
float rv_cover = max(SnowCover,rv_air.z);
float rv_white = smoothstep(.215,.61,dot(ALBEDO,vec3(.26,.66,.08)));
float rv_powder = rv_top*rv_cover*rv_white;
float rv_crust = rv_ice*rv_top*(1.-.91*rv_powder)*rv_open;
ROUGHNESS=mix(ROUGHNESS,.83+.115*rv_grit,rv_powder);
ROUGHNESS=mix(ROUGHNESS,.215+.17*rv_grit,rv_crust);
ALBEDO=mix(ALBEDO,min(vec3(.74,.785,.83),ALBEDO*vec3(.915,.955,.984)),rv_powder);
vec3 rv_slope=normalize(rv_n+vec3(NORMAL_MAP.x-.5,0.,NORMAL_MAP.y-.5)*.35);
vec3 rv_reflect=reflect(mat3(INV_VIEW_MATRIX)*(-VIEW),rv_slope);
float rv_glint=smoothstep(.986,.999,clamp(dot(rv_reflect,rv_sun),0.,1.));
SPECULAR+=rv_glint*rv_powder*rv_near*(1.-CityLightPhase)*.132;
