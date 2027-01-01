// Read the actual scanned normal, roughness and occlusion. A road kit can
// optionally map metres into a non-repeating block mask, see inputs.
float rv_top = smoothstep(.66,.943,rv_n.y)*(1.-smoothstep(.25,.72,METALLIC));
float rv_near = 1.-smoothstep(17.,52.,length(VERTEX));
float rv_grit = clamp(length(NORMAL_MAP.xy-.5)*4.,0.,1.);
float rv_open = smoothstep(.43,.92,AO);
vec2 rv_zone = rv_p.xz-rv_block.xy;
vec3 rv_mask = vec3(1.,0.,0.);
if(rv_block.z>0. && rv_block.w>0. && all(greaterThanEqual(rv_zone,vec2(0.))) && all(lessThan(rv_zone,rv_block.zw))) {
	rv_mask=textureLod(rv_road_map,rv_zone/rv_block.zw,clamp(log2(max(1.,length(VERTEX)*.08)),0.,5.)).rgb;
}
float rv_wet = WorldWetness*rv_top*(1.-.75*rv_mask.g);
// A patch of retained film follows the native scan. Open shoulders stay
// matte while joints and existing wheel hollows coalesce into small pools.
vec2 rv_tile=mat2(vec2(.73,.68),vec2(-.68,.73))*rv_p.xz*.295;
vec2 rv_id=floor(rv_tile);
vec2 rv_fr=smoothstep(vec2(0.),vec2(1.),fract(rv_tile));
float rv_sag=mix(mix(rv_seed(rv_id),rv_seed(rv_id+vec2(1.,0.)),rv_fr.x),
	mix(rv_seed(rv_id+vec2(0.,1.)),rv_seed(rv_id+vec2(1.)),rv_fr.x),rv_fr.y);
float rv_scan=ROUGHNESS;
float rv_flood=1.-smoothstep(.111,.267,rv_scan);
float rv_basin=smoothstep(.61,.92,rv_sag*.8+(1.-AO)*.41+.18*rv_wet-.16*rv_grit);
// Water wicks into shallow joints before flooding the open crowns.
float rv_joint = smoothstep(.026,.21,1.-AO)*(1.-smoothstep(.31,.65,1.-AO))*(1.-rv_grit*.64);
float rv_pool=rv_mask.r*max(rv_basin,rv_flood)*rv_wet*rv_open;
rv_pool=max(rv_pool,rv_joint*rv_wet*rv_mask.r*.57);
float rv_stone=clamp(rv_scan*.76+.114*rv_grit,.402,.632);
ROUGHNESS=mix(mix(rv_scan,rv_stone,rv_wet),.079+.059*rv_grit,rv_pool);
// A sky return at the horizon is not an unoccluded white hemisphere.
// Restrict this replacement to wet surfaces, preserving the donor BRDF.
vec3 rv_bounce=mix(rv_horizon,rv_apex,clamp(dot(rv_n,mat3(INV_VIEW_MATRIX)*VIEW),0.,1.));
RADIANCE=vec4(rv_bounce*(.37+.23*rv_open),rv_wet*(.71-.33*rv_pool));
ALBEDO*=1.-rv_wet*(.106+.074*rv_sag+.115*rv_pool+.034*rv_joint)-.09*rv_mask.b;
NORMAL_MAP_DEPTH*=1.-.77*rv_pool;
// Two long wavelengths in metres suggest repaving, different aggregate and
// local abrasion. Never overwrite asphalt markings or snow/sand material IDs:
// only vary the underlying diffuse response of dark, porous, horizontal road.
float rv_porous=rv_top*rv_near*(1.-smoothstep(.15,.36,dot(ALBEDO,vec3(.2126,.7152,.0722))))*smoothstep(.24,.56,rv_scan);
float rv_cell_width=rv_seed(rv_id+vec2(19.,53.));
float rv_patch=smoothstep(.20,.76,rv_sag+.12*(rv_cell_width-.5));
float rv_track=.50+.50*cos(rv_tile.x*2.7+rv_sag*1.3);
float rv_irregular=mix(.90,1.12,rv_patch)*(1.-.105*rv_track);
ALBEDO*=mix(1.,rv_irregular*(1.-.14*rv_wet*rv_patch),rv_porous);
ROUGHNESS=mix(ROUGHNESS,clamp(ROUGHNESS+.16*(rv_track-.5),.09,.95),rv_porous*(1.-rv_pool));

SPECULAR=mix(SPECULAR,.49,.72*rv_wet);
EMISSION*=mix(1.,.89+.11*rv_pool,rv_wet);
if(rv_road_contact && rv_near>0. && rv_top>.01) {
	vec3 rv_dist=rv_p-rv_foot.xyz;
	float rv_feet = (1.-smoothstep(.025,.29,dot(rv_dist.xz,rv_dist.xz)))*(1.-smoothstep(.04,.24,abs(rv_dist.y)))*rv_foot.w;
	vec3 rv_delta=rv_p-rv_vehicle.xyz;
	vec2 rv_ax=vec2(cos(rv_vehicle.w),-sin(rv_vehicle.w));
	vec2 rv_local=vec2(dot(rv_delta.xz,rv_ax),dot(rv_delta.xz,vec2(-rv_ax.y,rv_ax.x)));
	vec2 rv_car=rv_local/max(vec2(.25),vec2(rv_chassis.x+.19,rv_chassis.w));
	float rv_height=1.-smoothstep(.12,.45,abs(rv_delta.y));
	float rv_body=(1.-smoothstep(.29,1.12,dot(rv_car,rv_car)))*rv_height;
	// Two separable axle distances describe all four grounded tyres in
	// the existing ground pass. The body shadow stays broad and soft;
	// isolated points of contact give different models different stance.
	vec2 rv_wheel=vec2(abs(abs(rv_local.x)-rv_chassis.x),
		min(abs(rv_local.y-rv_chassis.y),abs(rv_local.y-rv_chassis.z)))/vec2(.185,.26);
	float rv_tread=(1.-smoothstep(.08,1.28,dot(rv_wheel,rv_wheel)))*rv_height;
	float rv_contact=max(max(rv_body*.88,rv_tread),rv_feet);
	AO *= 1.-rv_contact*.36*rv_near;
	ALBEDO *= 1.-rv_contact*.115*rv_near;
}
// Gradients must be evaluated outside the divergent puddle branch.
// Widen the crest by a pixel then suppress subpixel impacts at grazing angles.
float rv_span=length(fwidth(rv_p.xz));
float rv_arrival=rv_pool*rv_air.y*rv_near*(1.-smoothstep(.013,.069,rv_span));
if(rv_arrival>.028) {
	vec2 rv_uv=rv_p.xz*2.37;
	vec2 rv_grid=floor(rv_uv);
	float rv_clock=rv_seconds*1.58+rv_seed(rv_grid);
	float rv_tick=fract(rv_clock);
	vec2 rv_center=vec2(rv_seed(rv_grid+13.),rv_seed(rv_grid+7.));
	rv_center=fract(rv_center+floor(rv_clock)*vec2(.317,.687));
	vec2 rv_d=fract(rv_uv)-.5+.26*(rv_center-.5);
	rv_d-=clamp(WindVector,vec2(-15.),vec2(15.))*(.002*rv_tick);
	float rv_r=length(rv_d);
	float rv_wave=(rv_r-.314*sqrt(rv_tick))/(.031+.81*rv_span);
	float rv_crest=rv_wave*exp(-rv_wave*rv_wave);
	float rv_arc=smoothstep(.0,.07,rv_tick)*(1.-rv_tick);
	NORMAL_MAP.xy+=rv_d/max(.009,rv_r)*rv_crest*.31*rv_arc*rv_arrival;
	ROUGHNESS+=.092*abs(rv_crest)*rv_arc*rv_arrival;
}
