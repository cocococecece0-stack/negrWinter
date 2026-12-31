if(ROUGHNESS>.56) SPECULAR=.31;
// Keep the native room volume, geometry openings, gutters and plate UVs.
// Modulate radiance *after* layer selection. Never light a solid wall.
float rv_lum = dot(EMISSION,vec3(.24,.67,.09));
float rv_vertical = 1.-smoothstep(.22,.78,abs(rv_n.y));
float rv_low = 1.-smoothstep(.32,2.9,rv_p.y);
float rv_salt = rv_low * rv_vertical * (1.-smoothstep(.7,.98,AO));
ALBEDO *= mix(vec3(1.),vec3(.78,.74,.69),rv_salt*(.44+.47*WorldWetness));
ROUGHNESS = mix(ROUGHNESS,clamp(ROUGHNESS*.81,.41,.62),rv_salt*WorldWetness*step(.55,ROUGHNESS));
if(rv_lum>.0003) {
	// Vertical grouping is constant over a pane even at grazing angles.
	float rv_storey = floor((rv_p.y+.04)/3.15);
	float rv_house = floor(dot(MODEL_MATRIX[3].xz,vec2(2.,3.)));
	float rv_tenant = rv_seed(vec2(rv_house,rv_storey));
	float rv_live = mix(.13,.48,smoothstep(.17,.82,rv_tenant));
	float rv_occupied = mix(.25,1.,smoothstep(.1,.56,rv_tenant+CityLightPhase*rv_live));
	float rv_fade = smoothstep(2.95,3.65,rv_p.y)*rv_vertical;
	vec3 rv_cool = vec3(.74,1.04,1.54);
	vec3 rv_hue = mix(rv_cool,mix(vec3(1.),rv_tint,.15),smoothstep(.23,.62,rv_seed(vec2(rv_storey,rv_house+.32))));
	float rv_room = mix(.34,.97,CityLightPhase)*rv_occupied;
	if(rv_city==0) rv_room*=mix(.38,1.,smoothstep(.44,.71,rv_tenant));
	EMISSION *= mix(vec3(.85),rv_hue*rv_room,rv_fade);
	EMISSION /= 1.+.39*max(EMISSION.r,max(EMISSION.g,EMISSION.b));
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
