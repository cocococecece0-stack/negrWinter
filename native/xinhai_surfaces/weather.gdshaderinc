#include "res://native/environment/conditions.gdshaderinc"
#include "res://native/xinhai_surfaces/shelter.gdshaderinc"
// Xinhai-local horizontal coordinates in metres, shared by the opaque
// substrate and the thin rain film. No TIME in any standing water mask.
float xh_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float xh_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f*f*(3.-2.*f);
	return mix(mix(xh_hash(i),xh_hash(i+vec2(1.,0.)),u.x),
		mix(xh_hash(i+vec2(0.,1.)),xh_hash(i+1.),u.x),u.y);
}

// Largest depressions are broad and shallow. Intermediate scales break
// up the waterline, the material's own pores and joints fill first.
float xh_low_spots(vec2 p) {
	vec2 q = vec2(dot(p,vec2(.8,.6)), dot(p,vec2(-.6,.8)));
	float slope = xh_noise(q*vec2(.34,.53)+3.81);
	float pools = xh_noise(p*1.26-8.17);
	return .61*slope + .27*pools + .12*xh_noise(q*5.44);
}

vec2 xh_cell(vec2 p) {
	return mod(p+50.,100.)-50.;
}

// Contact with the already placed terrace sets and trees. Compacted
// soil thins on the walking route. The south stairs have no west trees.
float xh_terrace(vec2 p) {
	float z = abs(p.y);
	float seat = clamp(round((p.x+33.)/3.3),0.,2.)*3.3-33.;
	float dx = min(abs(p.x-seat),min(abs(p.x-18.),abs(p.x-32.)));
	float at_table = 1.-smoothstep(.22,1.33,length(vec2(dx*.86,p.y+20.3)));
	float trunk = min(abs(p.x+12.),min(abs(p.x-15.),min(abs(p.x-36.),abs(p.x-43.))));
	if (p.y<0.) trunk = min(trunk,min(abs(p.x+41.),abs(p.x+17.4)));
	float at_tree = 1.-smoothstep(.2,1.39,length(vec2(trunk,z-19.35)));
	return max(at_table*.67,at_tree);
}

// x sediment, y occlusion, z retention, w exposure to rain
vec4 street_site(vec2 p) {
	vec2 local = xh_cell(p);
	vec2 b = abs(local);
	float z = abs(p.y);
	float edge = min(b.x,b.y);
	float dirt = 0.;
	float contact = 0.;
	float pool = 0.;
	float exposed = 1.;
	if (z<50.) {
		float wall = 1.-smoothstep(.0,1.17,abs(z-10.18));
		if (z<10.) wall = 1.-smoothstep(.0,.83,abs(b.x-3.88));
		else wall *= smoothstep(3.8,4.3,b.x);
		float line = 1.-smoothstep(.0,.53,abs(z-18.38));
		float apron = xh_box(vec2(b.x-26.,z-25.),vec2(13.,.06),1.4);
		contact = max(wall*.7,apron);
		dirt = max(contact,line*.86);
		pool = .15*wall + .14*line;
		if (abs(p.x)<50. && abs(z-20.)<2.9) {
			float terrace = xh_terrace(p);
			dirt = max(dirt,terrace);
			contact = max(contact,terrace);
		}
		float arcade = xh_box(vec2(b.x-26.,z-34.25),vec2(13.,10.95),.56);
		float gate = xh_box(vec2(local.x,z-18.),vec2(5.6,2.5),.6);
		float porch_z = 20.*(1.-2.*mod(floor(p.x*.01+.5),2.));
		float porch = xh_box(local-vec2(-26.,porch_z),vec2(10.,2.),.57);
		float dock = xh_box(vec2(local.x-26.,z-11.93),vec2(2.92,1.46),.42);
		if (p.x < -150. || p.x > 250.) dock = 0.;
		exposed = 1.-max(max(arcade,gate),max(porch,dock));
	} else {
		float kerb = 1.-smoothstep(0.,.57,abs(edge-4.91));
		float tyre = 1.-smoothstep(.08,.57,abs(abs(edge-2.46)-.77));
		float apron = min(abs(b.x-12.),abs(b.y-12.));
		dirt = max(kerb,.32*(1.-smoothstep(.0,1.35,apron))*step(8.,edge));
		contact = .36*kerb;
		pool = .135*kerb+.074*tyre;
		if (abs(p.x)<50. && abs(p.y+300.)<50.) {
			exposed = xh_garden_exposure(local);
			float x = clamp(round((p.x+20.)/6.),-2.,2.)*6.-20.;
			float bed = xh_box(vec2(p.x-x,b.y-7.),vec2(2.45,1.76),.69);
			dirt = max(dirt,bed);
			contact = max(contact,bed);
		} else if (abs(p.x)<50. && abs(p.y-300.)<50.) {
			exposed = xh_yard_exposure(local);
		}
	}
	return vec4(dirt,contact,pool,exposed*xh_stop_exposure(p));
}

// x pore saturation, y connected surface film
vec2 xh_wetness(vec2 p, float depression, float exposure, float pores, float amount) {
	float low = xh_low_spots(p) + depression;
	float moisture = amount * mix(.055,1.,exposure);
	float damp = clamp(moisture*(.29+.70*low+.41*pores),0.,1.);
	// A moving waterline drains high joints first, retaining pooled water
	// below the camber as the thin surface film evaporates.
	float film = smoothstep(.605,.724,low+.085*pores-.34*(1.-moisture))
		* smoothstep(.13,.71,moisture);
	return vec2(damp,film);
}
