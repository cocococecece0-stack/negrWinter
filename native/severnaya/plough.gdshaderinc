// Two pass tracks through the arch. Resolve across the tyre separately
// from travel so a grazing ray filters the chevrons before the whole rut.
uniform sampler2D yard_orm : repeat_enable, filter_linear_mipmap_anisotropic;

void ploughed_lane(vec2 pos, vec2 uv_m, float detail, vec4 macro, vec4 crust,
		vec4 surface, float storm, float basin_height, float slop, float drift,
		float fracture, vec3 frost_chip, vec4 grains,
		inout vec3 albedo, inout float rough, inout vec3 bump,
		inout float depth, inout float ao) {
	vec2 dx = dFdx(uv_m);
	vec2 dy = dFdy(uv_m);
	vec2 pixel = abs(dx)+abs(dy);
	float side = sign(pos.x);
	float turn = smoothstep(6.,18.,pos.y);
	// Steering starts before the throat. Keep each axle parallel, even
	// where the two paths merge into the centre of the underpass.
	float axis = 1.19+.93*turn+.095*sin(.41*pos.y+side)+.04*sin(.77*pos.y);
	float path = abs(pos.x)-axis;
	float wheel = abs(path)-.806;
	float gap = abs(wheel);
	float lip = exp(-abs(gap-.163-.041*fracture)*24.)*smoothstep(-.27,.24,fracture);
	float scour = 1.-smoothstep(.084,.33,gap);
	float broad = 1.-smoothstep(.19,.63,gap);
	float curb = smoothstep(3.48,4.88,abs(pos.x)+.42*(slop-.5));
	vec3 orm = textureGrad(yard_orm,uv_m/3.,dx/3.,dy/3.).rgb;
	float high = .42*fracture+.50*(macro.a-.52)+.54*(crust.a-.56)+.46*(orm.g-.68);
	float ridges = .24*fracture+.33*(slop-.53)+.38*(basin_height-.56)+.29*(drift-.64);
	float mix_height = .41+high+ridges+.25*lip-.32*scour-.13*broad+.41*storm;
	float retained = smoothstep(.26,.71,mix_height);
	float shoulder = smoothstep(.06,.76,curb+high+.25*storm)*curb;
	float snow_cover = max(shoulder,retained*(.55+.24*storm));
	float compressed = scour*(1.-.37*storm);
	float pool = smoothstep(.085,.151,-high-ridges+.081*broad-.086*lip);
	pool *= (1.-smoothstep(.12,.38,snow_cover))*(1.-.92*storm);
	float wet = max(pool,(.23+.54*compressed)*smoothstep(-.24,.19,.08-high))*(1.-shoulder);
	// Keep warm dirty slush separate from the windrow cap. The primary
	// 3 m and aerial 30 m scans still show through raised dry aggregate.
	vec3 dry = clamp(albedo,vec3(.009),vec3(.038))*(.74+.30*orm.r);
	vec3 slush = crust.rgb*vec3(.81,.715,.625)*(.69+.39*surface.b);
	vec3 fresh = textureGrad(snow,uv_m*.5,dx*.5,dy*.5).rgb;
	slush = mix(slush,clamp(fresh,vec3(.48),vec3(.77,.80,.83)),max(shoulder,storm*.79));
	float grains_left = smoothstep(-.24,.35,fracture+.19*curb-.26*scour);
	float salt = (.17+.61*grains_left)*(1.-pool)*(1.-.66*compressed);
	dry = mix(dry,frost_chip,salt);
	vec3 ground = mix(dry*(1.-.48*wet),slush,snow_cover);
	ground += vec3(.11,.119,.124)*lip*clamp(.58+2.*ridges+high,.0,1.);
	ground *= 1.-.38*compressed;
	ground *= .73+.27*smoothstep(.16,.42,macro.b);
	float response = mix(.70+.19*orm.g,.42,wet);
	response = mix(mix(response,.85+.13*surface.a,snow_cover),.056+.052*surface.a,pool);
	vec2 micro = textureGrad(asphalt_n,uv_m*1.19,dx*1.19,dy*1.19).xy-.5;
	vec2 slope = mix(bump.xy+.32*micro*(1.-smoothstep(.005,.024,pixel.y)),surface.rg,snow_cover);
	slope = mix(slope,grains.xy,salt*(1.-snow_cover));
	response = mix(response,grains.a,salt*(1.-snow_cover));
	float occ = mix(orm.r,surface.b,snow_cover)*(.97-.16*scour);
	// Blender pressure bake. Only the mould repeats every 512 mm. The
	// displaced bank and the amount picked up follow the underlying scan.
	if (gap<.198 && pixel.x<.12) {
		float forward = side*(uv_m.y+.047*pos.x);
		float handed = sign(path);
		vec2 tile = vec2(step(.0,side),0.);
		float span = max(pixel.x,.43*pixel.y);
		vec4 mould = press_stamp(vec2(wheel*handed,forward),tile,span);
		mould.xy *= side;
		float resolve = (1.-smoothstep(.016,.10,span))*(1.-smoothstep(.147,.198,gap));
		float amount = resolve*clamp(.91+1.38*ridges+.3*storm-.55*pool,.06,1.);
		float raised = max(mould.a,.48*(1.-mould.b)*scour);
		ground += vec3(.134,.144,.153)*raised*amount;
		ground *= 1.-.71*mould.b*amount;
		occ *= 1.-.47*mould.b*amount;
		response = mix(response,.89,amount*raised);
		response = mix(response,.29,amount*mould.b);
		slope += .51*mould.xy*amount;
	}
	albedo = mix(albedo,ground,detail);
	rough = mix(rough,response,detail);
	ao = mix(1.,occ,detail);
	bump.xy = clamp(slope,vec2(.01),vec2(.99));
	depth = mix(1.17,.12,pool);
}
