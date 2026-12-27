shader_type spatial;
// Four heights per 100 m cell: north-west, north-east, south-west, south-east.
// One analytic ray against the waterfront. No scene copy or second viewport.
uniform vec4 heights[9];
uniform vec4 rises[9];
uniform vec4 ferries = vec4(90.);
uniform bool full_detail = false;
uniform bool night = false;
uniform float rain = 0.;
uniform vec3 horizon : source_color = vec3(.94,.68,.50);
uniform vec3 zenith : source_color = vec3(.15,.26,.46);
varying vec3 canal;

void vertex() {
	canal = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(12000.,0.,0.);
}

void fragment() {
	vec2 p = canal.xz;
	float dist = length(VERTEX);
	float detail = 1.-smoothstep(22.,110.,dist);
	vec2 large = vec2(sin(dot(p,vec2(1.29,.76))+TIME*1.21),
		cos(dot(p,vec2(-.58,2.1))-TIME*1.58));
	vec2 fine = vec2(sin(p.y*8.+p.x*3.1-TIME*2.5),cos(p.x*5.1-p.y*5.3+TIME*2.2));
	vec2 slope = .021*large + (.008+.013*rain)*fine*detail;
	float cell = floor(p.x*.01+.5);
	float boat_z = ferries[int(clamp(cell+1.,0.,3.))];
	vec2 delta = vec2(p.x-cell*100.-26.,p.y-boat_z);
	float valid = step(-1.,cell)*step(cell,2.)*step(abs(boat_z),9.);
	float ring = length(max(abs(delta)-vec2(1.77,1.93),vec2(.0)));
	float wake = valid*(1.-smoothstep(.0,3.4,ring))*detail;
	slope += delta*.009*wake*sin(11.*ring-TIME*4.1);
	if (full_detail && dist<55.) {
		vec2 capillary = vec2(sin(33.*p.x+9.*p.y-TIME*3.8),cos(27.*p.y-4.*p.x+TIME*5.));
		slope += .004*capillary*(1.-smoothstep(14.,55.,dist));
	}
	if (rain>.0 && dist<44.) {
		vec2 grid = p*1.86;
		vec2 q = fract(grid)-.5;
		float age = fract(TIME*1.45+dot(floor(grid),vec2(.357,.726)));
		float drop = length(q)-age*.48;
		slope += q*(.24*(1.-age)*sin(drop*75.)*exp(-31.*abs(drop)))*(1.-smoothstep(19.,44.,dist));
	}
	vec3 n = normalize(vec3(slope.x,1.,slope.y));
	vec3 view_world = mat3(INV_VIEW_MATRIX)*VIEW;
	vec3 ray = reflect(-view_world,n);
	float shore = sign(ray.z);
	float travel = (25.-p.y*shore)/max(abs(ray.z),.035);
	float x = p.x+ray.x*travel;
	float y = max(0.,canal.y+travel*ray.y);
	float block = floor(x*.01+.5);
	float local_x = x-100.*block;
	int slot = int(clamp(block+4.,0.,8.));
	vec4 row = heights[slot];
	vec2 bank = mix(row.xy,row.zw,step(0.,shore));
	float roof = mix(bank.x,bank.y,step(0.,local_x));
	float edge = abs(abs(local_x)-26.);
	vec2 step_heights = mix(rises[slot].xy,rises[slot].zw,step(0.,shore));
	float rise = mix(step_heights.x,step_heights.y,step(0.,local_x));
	float inset = 6.5*smoothstep(roof-.3,roof+rise,y);
	float mask = (1.-smoothstep(12.,13.5,edge+inset))*(1.-smoothstep(roof+rise-1.,roof+rise+1.,y));
	mask *= (1.-smoothstep(110.,175.,travel))*step(abs(block),4.);
	vec3 sky = mix(horizon,zenith,smoothstep(.02,.68,ray.y));
	float floors = smoothstep(.04,.14,fract(y/3.15));
	float bay = smoothstep(.06,.14,fract((local_x-sign(local_x)*26.)*12./26.));
	vec3 facade = mix(vec3(.024,.082,.12),vec3(.07,.17,.19),floors*bay);
	facade += vec3(.16,.33,.30)*(1.-smoothstep(.02,.13,abs(fract(y/12.6)-.5)))*detail;
	if (night) {
		float seed = fract(dot(floor(vec2(local_x*12./26.,y/3.15)),vec2(.376,.719)));
		facade = facade*.41+vec3(.86,.43,.17)*floors*bay*step(.56,seed)*detail;
	}
	if(abs(block)<.5){
		float span = abs(mod(local_x-26.*sign(local_x),26./6.)-26./12.);
		float reveal = 1.-smoothstep(1.65,1.92,span);
		float masonry = max(step(local_x,0.)*step(shore,0.),step(0.,local_x)*step(0.,shore));
		vec3 stone = mix(vec3(.32,.296,.22),vec3(.29,.098,.041),masonry);
		vec3 panes = mix(vec3(.022,.047,.059),facade,.66);
		facade = mix(stone*(night ? .14 : .83),panes,reveal*floors);
		float arcade = (1.-smoothstep(6.,6.4,y))*(1.-smoothstep(1.64,1.94,length(vec2(span,max(0.,y-3.47)))));
		float awning = 1.-smoothstep(.13,.43,abs(y-4.56));
		facade = mix(facade,vec3(.083,.05,.036),arcade);
		facade = mix(facade,mix(vec3(.026,.16,.12),vec3(.39,.049,.019),masonry),awning);
		facade += vec3(1.,.44,.14)*arcade*(night ? .85 : .27)/(1.+6.*abs(y-2.94));
	}
	vec3 mirror = mix(sky,facade,mask);
	// Reflect the two static waterfront landmarks in front of the towers.
	// The same tilted ray drives the roof and lanterns, including across cells.
	float gate_t = (18.-p.y*shore)/max(abs(ray.z),.035);
	float gate_x = abs(mod(p.x+ray.x*gate_t+50.,100.)-50.);
	float gate_y = canal.y+gate_t*ray.y;
	float gate_fade = (1.-smoothstep(38.,88.,gate_t))*step(0.,gate_y);
	float post = 1.-smoothstep(.31,.55,abs(gate_x-4.));
	float eave = 1.-smoothstep(6.1,6.7,gate_x);
	float tile = pow(min(gate_x/6.7,1.),4.);
	eave *= smoothstep(4.5,4.89,gate_y-tile)*(1.-smoothstep(6.7,7.,gate_y-.33*tile));
	mirror = mix(mirror,vec3(.32,.045,.018),post*gate_fade*(1.-smoothstep(4.6,5.2,gate_y)));
	mirror = mix(mirror,vec3(.024,.11,.12),eave*gate_fade);
	vec2 lamp = vec2(gate_x-2.52,gate_y-3.7)*vec2(2.3,1.6);
	mirror += vec3(1.7,.31,.06)*gate_fade/(1.+dot(lamp,lamp)*2.);
	// The arch is in front of the gate. Intersect its two lateral planes.
	float sx = max(.015,abs(ray.x));
	float bx = mod(p.x+50.,100.)-50.;
	float bt = (abs(bx)-4.12)/sx;
	float bz = p.y+ray.z*bt;
	float by = canal.y+ray.y*bt;
	float arch = 4.65*(1.-bz*bz*.01);
	float hit = step(.0,bt)*step(ray.x*bx,0.)*step(abs(bz),10.)*(1.-smoothstep(28.,65.,bt));
	float style = mod(floor(p.x*.01+.5),3.);
	vec3 lacquer = style<.5 ? vec3(.51,.073,.029) : (style<1.5 ? vec3(.035,.21,.16) : vec3(.012,.06,.099));
	mirror = mix(mirror,lacquer,hit*(1.-smoothstep(.18,.35,abs(arch-by))));
	// Sample the four real ferry positions at the deck and canopy planes.
	// Analytic silhouettes keep the mobile renderer on a single pass.
	float rise_inv = 1./max(.052,ray.y);
	vec2 deck_hit = delta+ray.xz*(.62*rise_inv);
	vec2 roof_hit = delta+ray.xz*(3.38*rise_inv);
	float hull = 1.-smoothstep(.88,1.09,length(deck_hit/vec2(2.34,2.61)));
	float roof_hit_mask = 1.-smoothstep(.91,1.08,max(abs(roof_hit.x)*.46,abs(roof_hit.y)*.48));
	mirror = mix(mirror,vec3(.022,.128,.126),max(hull,roof_hit_mask)*valid*detail);
	float lamp_t = (10.2-shore*p.y)/max(abs(ray.z),.035);
	vec2 glow_pos = vec2(abs(mod(p.x+ray.x*lamp_t+50.,100.)-50.)-17.,canal.y+lamp_t*ray.y-4.1);
	glow_pos *= vec2(1.9,.79);
	mirror += vec3(1.36,.67,.18)*(night ? 1. : .23)*detail/(1.+dot(glow_pos,glow_pos)*2.7);
	float fresnel = .16+.72*pow(1.-clamp(dot(view_world,n),0.,1.),4.);
	float shore_dist = 10.-abs(p.y);
	float seam = 1.-smoothstep(0.,.95,shore_dist+.08*fine.x);
	// Shadow under the quay and a broken line where the swell hits stone.
	float wash = 1.-smoothstep(.015,.09,abs(shore_dist-.28+.09*large.y));
	float cover = 1.-smoothstep(4.,5.26,abs(mod(p.x+50.,100.)-50.));
	ALBEDO = mix(vec3(.009,.077,.087),vec3(.012,.04,.038),seam)*(.9+.09*large.y);
	EMISSION = mirror*fresnel*.72*(1.-.77*seam)*(1.-.87*cover);
	EMISSION += vec3(.045,.127,.112)*wash*(.62+.38*fine.y);
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
	ROUGHNESS = .13+.13*seam+.06*(1.-detail);
	EMISSION += wake*vec3(.055,.094,.082)*(1.-smoothstep(.02,.23,ring));
	METALLIC = .045;
}
