if(ROUGHNESS>.56) SPECULAR=.31;
// Keep the native room volume, geometry openings, gutters and plate UVs.
// Modulate radiance *after* layer selection. Never light a solid wall.
float rv_lum = dot(EMISSION,vec3(.24,.67,.09));
float rv_vertical = 1.-smoothstep(.22,.78,abs(rv_n.y));
float rv_low = 1.-smoothstep(.32,2.9,rv_p.y);
float rv_salt = rv_low * rv_vertical * (1.-smoothstep(.7,.98,AO));
ALBEDO *= mix(vec3(1.),vec3(.78,.74,.69),rv_salt*(.44+.47*WorldWetness));
ROUGHNESS = mix(ROUGHNESS,clamp(ROUGHNESS*.81,.41,.62),rv_salt*WorldWetness*step(.55,ROUGHNESS));
// Give every floor a coherent use instead of glowing all equally. Use
// metric world addresses, so a streamed tile or merged mesh gets the same
// aging and room lighting; no update loop and no extra texture.
float rv_address = floor(rv_p.x * .031) + floor(rv_p.z * .031) * 113.;
float rv_storey = floor((rv_p.y+.04)/3.15);
float rv_front_axis = abs(rv_n.x)>abs(rv_n.z) ? rv_p.z : rv_p.x;
float rv_front = abs(rv_n.x)>abs(rv_n.z) ? floor(rv_p.x*.4) : floor(rv_p.z*.4);
float rv_interior = smoothstep(2.95,3.65,rv_p.y)*rv_vertical;
if(rv_lum>.0003) {
    float rv_floor = rv_seed(vec2(rv_address+rv_front*.61,rv_storey));
    float rv_suite = rv_seed(vec2(floor(rv_front_axis/5.6),rv_storey+rv_address*.067));
    float rv_tenant=rv_floor*.66+rv_suite*.34;
    // The cool blue sky return is still readable in shuttered rooms.
    // Lit floors largely share a color, with vacancies and dark sections.
    float rv_use = smoothstep(.20,.73,rv_tenant);
    float rv_room = mix(.28,.92,rv_use);
    // Stagger warm-up by dwelling rather than switching a whole facade.
    float rv_start=.09+.54*rv_suite;
    float rv_lit=smoothstep(rv_start,rv_start+.32,CityLightPhase);
    float rv_light = mix(.23,1.27,rv_lit)*rv_room;
    vec3 rv_hue = mix(vec3(.83,.95,1.22),vec3(1.06,.89,.70),smoothstep(.24,.68,rv_floor));
    if(rv_city==0) {
        float rv_bounce=rv_lit*rv_use*rv_use;
        rv_light*=mix(.76,1.12,rv_use);
        rv_hue=mix(rv_hue,vec3(1.42,1.00,.59),rv_bounce);
    }
    if(rv_city==3) rv_light*=.86;
    rv_hue=mix(rv_hue,vec3(1.20,.85,.57),rv_lit*(.18+.44*rv_use));
    EMISSION *= mix(vec3(.92),rv_hue*rv_light,rv_interior);
    EMISSION /= 1.+.51*max(EMISSION.r,max(EMISSION.g,EMISSION.b));
}
// Repaint sections at building scale, while rain streaks run vertically on
// each actual wall rather than across windows or architectural moldings.
// Retain the original scan, mortar and UVs underneath this low-frequency patina.
float rv_porosity=rv_vertical*(1.-smoothstep(.12,.40,METALLIC))*smoothstep(.48,.76,ROUGHNESS);
if(rv_porosity>.002) {
    float rv_age=rv_seed(vec2(rv_address,rv_front*.36+float(rv_city)*17.36));
    float rv_gauge=(rv_front_axis+.42*rv_front)*1.41;
    float rv_col=floor(rv_gauge);
    float rv_side=rv_seed(vec2(rv_col,rv_front+float(rv_city)*17.));
    float rv_streak=rv_seed(vec2(rv_col+1.,rv_front+float(rv_city)*17.));
    float rv_lane=mix(rv_side,rv_streak,smoothstep(.0,1.,fract(rv_gauge)));
    float rv_brush=smoothstep(.57,.85,rv_lane)*(.54+.46*rv_age);
    float rv_band=.28+.72*(1.-smoothstep(.0,12.,rv_p.y));
    float rv_weeping=rv_brush*rv_band*(.36+.64*(1.-AO));
    float rv_distinct=.57+.43*rv_age;
    vec3 rv_pigment=rv_city==0 ? vec3(.93,.96,.97) :
        rv_city==1 ? vec3(1.03,.99,.94) : rv_city==2 ? vec3(1.015,.965,.935) : vec3(.96,.98,1.);
    float rv_luma=dot(ALBEDO,vec3(.2126,.7152,.0722));
    vec3 rv_mineral=mix(ALBEDO,vec3(rv_luma),.11+.14*rv_distinct);
    ALBEDO=mix(ALBEDO,rv_mineral*rv_pigment*(.85+.18*rv_age)*(1.-.24*rv_weeping),rv_porosity);
    ROUGHNESS=mix(ROUGHNESS,max(.73,ROUGHNESS),rv_porosity*.51);
    AO*=1.-rv_porosity*rv_weeping*.13;
}
// Shelter at joints, rain on the windward face and powder on ledges.
if(rv_lum<.001 && METALLIC<.28 && ROUGHNESS>.42) {
	float rv_lip=smoothstep(.47,.93,rv_n.y);
	float rv_windward=clamp(-dot(rv_n.xz,WindVector)*.075,0.,1.);
	float rv_pore=1.-smoothstep(.53,.99,AO);
	float rv_edge_film=WorldWetness*clamp(.18+.54*rv_pore+.31*rv_windward+.46*rv_lip,0.,1.);
	float rv_rime=SnowCover*rv_lip*smoothstep(.29,.62,.49+.34*rv_pore-.19*rv_windward);
	ALBEDO=mix(ALBEDO*(1.-.213*rv_edge_film),vec3(.528,.59,.671),.69*rv_rime);
	ROUGHNESS=mix(mix(ROUGHNESS,max(.39,ROUGHNESS*.68),rv_edge_film),.923,rv_rime);
	AO_LIGHT_AFFECT=max(AO_LIGHT_AFFECT,.28*rv_pore);
}
