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
float rv_basin = 1.-smoothstep(.12,.64,ROUGHNESS+.24*rv_grit-.18*(1.-AO));
float rv_pool = rv_mask.r*rv_basin*rv_wet*rv_open;
float rv_stone = mix(.587,.805,rv_grit);
ROUGHNESS = mix(ROUGHNESS,mix(rv_stone,.074+.033*rv_grit,rv_pool),rv_wet);
ALBEDO *= 1.-.092*rv_wet*(1.-.65*rv_pool)-.09*rv_mask.b;
EMISSION *= mix(1.,.58+.38*rv_pool,rv_wet);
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
if(rv_pool*rv_air.y*rv_near>.04) {
	vec2 rv_uv=rv_p.xz*2.37;
	float rv_clock=TIME*1.58+rv_seed(floor(rv_uv));
	vec2 rv_d=fract(rv_uv)-.5;
	float rv_r=length(rv_d);
	float rv_tick=fract(rv_clock);
	float rv_wave=rv_r-rv_tick*.44;
	NORMAL_MAP.xy+=rv_d*exp(-rv_wave*rv_wave*540.)*.064*(1.-rv_tick)*rv_air.y*rv_pool*rv_near;
}
