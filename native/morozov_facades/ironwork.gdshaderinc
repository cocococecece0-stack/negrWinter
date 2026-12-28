// Metres, horizontal road tops only. Cast iron sewer cover in the service
// strip, broken wet annulus outside the frame, a pair of keyholes and
// crossed grip ribs. Keep the scanned aggregate around the repair cut.
uniform vec4 parked_xz = vec4(100000.);

void inspection_lid(vec2 xz, float px, float grain, float snow_load,
		inout vec3 colour, inout float rough, inout vec3 bump,
		inout float metalness, inout float occ) {
	vec2 cell = floor((xz+50.)*.01);
	vec2 local = xz-cell*100.;
	float sector = mod(cell.x+3.*cell.y,4.);
	vec2 d = local-vec2(sector<2. ? -5.32 : 5.48,13.7+sector*7.6);
	if (sector==0.) d = local-vec2(-3.82,13.7);
	float r = length(d);
	if (r<.632 && px<.042) {
		vec2 st = vec2(d.x,-d.y)*.72;
		vec3 orm = textureLod(metal_arm,st,clamp(log2(max(1.,px*738.)),0.,5.)).rgb;
		float contact = 1.-smoothstep(.363,.568,r+.16*(grain-.51));
		float gap = 1.-smoothstep(.006,.016+px,abs(r-.328));
		float bead = 1.-smoothstep(.005,.013+px,min(abs(r-.282),abs(r-.354)));
		vec2 diamond = abs(fract(vec2(d.x+d.y,d.x-d.y)*14.)-.5);
		float grate = (1.-smoothstep(.045,.17+px*11.,min(diamond.x,diamond.y)))
			*(1.-smoothstep(.258,.264+px,r))*(1.-smoothstep(.007,.021,px));
		float key = 1.-smoothstep(.011,.023+px,length(abs(d)-vec2(.233,.0)));
		float visible = (1.-smoothstep(.013,.042,px))*(1.-.71*smoothstep(.54,.93,snow_load));
		float lid = visible*(1.-smoothstep(.366-px,.373+px,r));
		vec3 iron = mix(vec3(.047,.057,.062),vec3(.161,.079,.042),smoothstep(.42,.78,orm.g));
		iron *= (.64+orm.r*.5+.63*grate+.6*bead)*(1.-.91*max(key,gap));
		colour = mix(colour*(1.-.42*contact*visible),iron,lid);
		rough = mix(rough,mix(.11,.48+.24*orm.g,1.-gap),lid);
		occ *= 1.-.85*max(key,gap)*lid;
		metalness = mix(metalness,.68*(1.-gap),lid);
		vec2 slope = textureLod(metal_n,st,clamp(log2(max(1.,px*738.)),0.,5.)).rg;
		slope += vec2(d.x,-d.y)*sign(.328-r)*gap*.61;
		bump.xy = mix(bump.xy,slope,lid);
	}
}

float vehicle_contact(vec2 xz) {
	vec2 bus = abs(xz-parked_xz.xy);
	vec2 car = abs(xz-parked_xz.zw);
	vec2 d = min(vec2(max((bus.x-1.02)*1.9,bus.y-3.35),
			max(car.x-1.89,(car.y-.674)*1.8)),vec2(1.));
	return 1.-smoothstep(-.32,.51,min(d.x,d.y));
}
