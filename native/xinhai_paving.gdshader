shader_type spatial;
#include "res://native/xinhai_surfaces/ripples.gdshaderinc"
// All ground batches share this opaque pass, including the distant ring.
uniform sampler2D metal : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D cement : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cement_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cement_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D aggregate_arm : repeat_enable, filter_linear_mipmap;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform float rain = 0.;
uniform bool night = false;
uniform bool economy = false;
#include "res://native/xinhai_surfaces/ground.gdshaderinc"
varying flat float kind;
varying flat float top;
varying vec3 world;
varying vec2 metres;

void vertex() {
	kind = round(INSTANCE_CUSTOM.r*4.);
	// Subtract the 12 km hub before adding the vertex. Preserve millimetre
	// joints, even on a whole 100 m cell and on the distant combined batch.
	world = (MODEL_MATRIX[3].xyz-vec3(12000.,0.,0.)) + mat3(MODEL_MATRIX)*VERTEX;
	top = NORMAL.y;
	BINORMAL = abs(top)>.5 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = cross(BINORMAL,NORMAL);
	metres = vec2(dot(world,TANGENT),dot(world,BINORMAL));
}

// Four 560 mm beds in a 2.24 m scan. Keep the fractured grout and
// the contact shadow in register with the normal, including mirrored rows.
Ground xh_flags(vec2 p, vec2 dx, vec2 dy, bool turn, vec3 tint, out float soak) {
	vec2 a = turn ? p.yx : p;
	float row = floor(a.y/.56);
	float flip = xh_hash(vec2(row,3.))>.5 ? 1. : -1.;
	vec2 scale = vec2(flip,1.)/2.24;
	vec2 uv = a*scale;
	// Half-bond the courses without stretching or splitting a slab.
	uv.x += .25*floor(4.*xh_hash(vec2(row,15.)))+.125*mod(row,2.);
	vec2 du = (turn ? dx.yx : dx)*scale;
	vec2 dv = (turn ? dy.yx : dy)*scale;
	vec3 scan = textureGrad(cement,uv,du,dv).rgb;
	vec4 armh = textureGrad(cement_arm,uv,du,dv);
	vec2 tilt = xh_slope(textureGrad(cement_n,uv,du,dv).rg);
	tilt.x *= flip;
	// Grout is already present in all four maps. A second analytic
	// bevel and cavity mask used to darken every edge a second time.
	float pore = 1.-smoothstep(.615,.704,armh.a);
	float seam = smoothstep(.765,.894,armh.g);
	float seed = xh_hash(floor(uv*4.));
	vec3 stone = scan*vec3(.58,.69,1.02)*tint;
	stone *= mix(vec3(.91,.93,.96),vec3(1.09,1.06,1.02),seed);
	soak = pore*(.49+.35*seam);
	// Dry grout stays chalky. xh_dampen handles the actual water film.
	float rough = clamp(armh.g+.064*(seed-.5),.46,.96);
	return Ground(stone,turn ? tilt.yx : tilt,armh.r,rough,0.);
}

// A second, oblique repair course interrupts the repeated longitudinal
// cracks. Follow the orientation of both sets of aggregate and normals.
Ground xh_road(vec2 p, float lane, float close_up, float width, bool along_x) {
	vec2 q = along_x ? p.yx : p;
	vec2 uv = q/3.;
	vec3 tar = texture(asphalt,uv).rgb;
	vec2 tilt = xh_slope(texture(asphalt_n,uv).rg);
	vec2 road_arm = texture(aggregate_arm,uv).rg;
	float grain = road_arm.g;
	float patch = xh_noise(q*vec2(.43,.23)+vec2(.347,-3.));
	if (!economy && close_up>0.) {
		mat2 rotation = mat2(vec2(.6,.8),vec2(-.8,.6));
		vec2 fill_uv = rotation*uv + vec2(.43,.36);
		float fade = smoothstep(.405,.594,patch+.19*(grain-.77))*close_up;
		tar = mix(tar,texture(asphalt,fill_uv).rgb*.81,fade);
		tilt = mix(tilt,transpose(rotation)*xh_slope(texture(asphalt_n,fill_uv).rg),fade);
		grain = mix(grain,texture(aggregate_arm,fill_uv).g,fade);
	}
	float fissure = smoothstep(.833,.97,grain)*(1.-smoothstep(.015,.09,xh_luma(tar)));
	float track = 1.-smoothstep(.085,.49,abs(abs(lane-2.46)-.77));
	float crown = smoothstep(.22,.8,patch);
	// Paint has losses on the aggregate and breaks down at turn-ins.
	float line = 1.-smoothstep(.036,.056+width,abs(lane-4.44));
	line *= smoothstep(.58,.75,grain-.05*patch)*(1.-fissure);
	line *= 1.-smoothstep(.065,.31,width);
	tar *= vec3(.75,.83,.89)*(.88+.27*crown-.14*track);
	tar = mix(tar,vec3(.49,.43,.285)*(.59+.57*grain),line);
	float rough = .245+.69*grain-.108*track-.09*line;
	tilt *= (.94-.22*track-.37*line);
	return Ground(tar,along_x ? tilt.yx : tilt,road_arm.r*(1.-.4*fissure),rough,0.);
}

// 30 cm tactile units. Ribs run along the route, warning studs replace
// them at bridge approaches. The edge profile affects the normal.
void xh_tactile(inout Ground s, vec2 p, float width, bool warning) {
	vec2 tile = mod(p+.15,.30)-.15;
	vec2 bead = mod(p+.03,.06)-.03;
	float groove = min(.15-abs(tile.x),.15-abs(tile.y));
	float bevel = 1.-smoothstep(.001,.004+width,groove);
	vec2 offset = warning ? bead : vec2(0.,bead.y);
	float r = length(offset);
	float rib = smoothstep(.004,.013,r)*(1.-smoothstep(.013,.019+width,r));
	float detail = 1.-smoothstep(.007,.037,width);
	s.tilt = mix(s.tilt*.32, offset*(.53/max(r,.001)),rib*detail);
	float y = xh_luma(s.albedo);
	s.albedo = vec3(.465,.226,.042)*(.62+2.86*y)*(1.-.58*bevel*detail);
	s.rough = .68-.16*rib*detail;
	s.ao *= 1.-.35*bevel*detail;
}

vec3 xh_coarse(vec2 p, bool tar) {
	return (1.-.21*world_film.y)*(tar ? texture(asphalt,p/3.).rgb*vec3(.75,.83,.89) :
		vec3(xh_luma(texture(cement,p/2.24).rgb))*vec3(1.38,1.42,1.47));
}

Ground xh_ground(vec2 p, vec2 dx, vec2 dy, float close_up) {
	vec2 local = xh_cell(p);
	vec2 b = abs(local);
	float z = abs(p.y);
	float lane = min(b.x,b.y);
	float pixel = max(.0005,max(length(dx),length(dy)));
	bool road = z>=50.;
	bool bridge = z<=10. && b.x<4.02;
	bool turn = b.x<b.y;
	if (close_up<=0.) {
		// The distant ring needs only the dominant diffuse and its mip chain.
		vec3 coarse = xh_coarse(p,road && lane<5.);
		return Ground(coarse,vec2(0.),1.,.81-.19*world_film.y,0.);
	}
	vec4 site = street_site(p);
	float soak = 0.;
	Ground s;
	if (road && lane<4.995) {
		s = xh_road(p,lane,close_up,pixel,!turn);
	} else if (road && lane<5.195) {
		vec2 q = vec2(turn ? p.y : p.x,lane-5.095);
		s = xh_precast(q,turn ? dx.yx : dx,turn ? dy.yx : dy,pixel,turn);
		float side = sign(turn ? local.x : local.y);
		float lip = (1.-smoothstep(.0,.016+pixel,lane-4.995))*close_up;
		if (turn) s.tilt.x = side*(s.tilt.x-.56*lip);
		else s.tilt.y = side*(s.tilt.y-.56*lip);
		s.albedo *= 1.-.44*lip;
	} else {
		// Mitre just the edging. A diagonal UV cut through the entire
		// courtyard splits photographed slabs and flips their normals.
		bool border = road && lane<5.70;
		bool rotated = bridge || (border && turn);
		vec3 tint = vec3(1.92,2.12,2.16);
		if (bridge) tint = vec3(1.21,1.45,1.52);
		else if (road) {
			float lot = xh_hash(floor(p*.01+.5));
			tint = mix(vec3(1.54,1.73,1.87),vec3(2.07,2.,1.85),lot);
			if (border) tint *= .64;
		} else if (z<11.5 || (z>17. && z<18.5)) {
			tint = vec3(.87,1.11,1.22);
		} else if (z>18.5) {
			tint = vec3(1.86,1.79,1.62);
		}
		s = xh_flags(p,dx,dy,rotated,tint,soak);
		// Expansion joints at the mitred verge and abutment, filtered by footprint.
		float gap = road ? abs(lane-5.70) : abs(z-10.);
		if (border) gap = min(gap,abs(b.x-b.y)*.7071);
		if (road || b.x<4.02) {
			float joint = (1.-smoothstep(.003,.012+pixel,gap))*(1.-smoothstep(.01,.08,pixel));
			s.albedo *= 1.-.36*joint;
			s.ao *= 1.-.31*joint;
			soak += .24*joint;
		}
		if (!road && !bridge && abs(z-15.65)<.15) {
			xh_tactile(s,vec2(p.x,z-15.65),pixel,b.x<4.2);
			s.tilt.y *= sign(p.y);
		}
	}
	if (close_up>0.) {
		float joint = max(.72*soak,1.-smoothstep(.59,.89,s.ao));
		if (!road && abs(z-18.38)<.57 && b.x>8.) {
			float runoff = length(vec2(mod(local.x-.5*sign(p.y)+2.5,5.)-2.5,(z-18.38)*2.));
			float rim = (1.-smoothstep(.27,.97,runoff))*close_up*step(b.x,46.);
			site.x += .39*rim;
			site.z -= .23*rim;
			s.ao *= 1.-.5*rim;
		}
		float patch = xh_noise(p*.27+13.7);
		s.albedo *= mix(1.,.83+.31*patch,close_up)*(1.-.27*site.y*close_up);
		s.ao *= 1.-.55*site.y*close_up;
		if (!economy && site.x+joint>.17) xh_deposit(s,p,site.x*(.38+.78*patch),joint,close_up);
		// Spray stays near the canal lip. Only sheltered pores retain it
		// on clear days. Ordinary streets still dry completely.
		float spray = !road && !bridge ? (1.-smoothstep(10.,14.9,z))*(.24+.49*patch) : 0.;
		if (world_film.y>.001 || spray>0.) {
			vec2 wet = xh_wetness(p,site.z+.21*soak,site.w,joint,max(spray,world_film.y));
			// Narrow trough on the carriageway side of the actual precast lip.
			float gutter = (1.-smoothstep(.064,.49,abs(lane-4.84)))*smoothstep(12.7,15.3,max(b.x,b.y));
			if(road) wet.y = max(wet.y,gutter*wet.x*smoothstep(.38,.76,patch+.18*joint));
			xh_dampen(s,wet*close_up,road && lane<5. ? .82 : 1.);
			// Match impact phases in the optional local reflection layer.
			float drops = world_film.x*wet.y*close_up;
			if (drops>.01 && pixel<.056) {
				s.tilt -= impact(p*2.98,TIME*1.99)*(.18*drops*(1.-smoothstep(.009,.056,pixel)));
			}
		}
	}
	// Resolve to the exact distant sample over the last part of the transition.
	if (close_up<.28) {
		float weight = smoothstep(0.,.28,close_up);
		vec3 coarse = xh_coarse(p,road && lane<5.);
		s.albedo = mix(coarse,s.albedo,weight);
		s.rough = mix(.81-.19*world_film.y,s.rough,weight);
	}
	return s;
}

void fragment() {
	float d = length(VERTEX);
	float close_up = 1.-smoothstep(30.,92.,d);
	vec3 color = COLOR.rgb;
	float rough = .84;
	float alloy = 0.;
	vec3 bump = vec3(.5,.5,1.);
	vec2 arm = vec2(1.,rough);
	float depth = .48;
	if (kind==3.) {
		// Preserve the finish of the existing non-ground batch.
		vec2 st = metres*.4;
		color *= .68+1.7*dot(texture(metal,st).rgb,vec3(.21,.72,.07));
		if (d<92.) bump = texture(metal_n,st).rgb;
		arm = texture(metal_arm,st).rg;
		float coat = world_film.y*max(top,.2);
		rough = (.26+.55*arm.g)*(1.-.27*coat);
		color *= 1.-.12*coat;
		alloy = .28;
	} else if (kind==4.) {
		if (top>.5 && world.y<.03) {
			Ground s = xh_ground(world.xz,dFdx(world.xz),dFdy(world.xz),close_up);
			color = s.albedo;
			rough = s.rough;
			alloy = s.alloy;
			arm.r = s.ao;
			bump.xy = .5 + s.tilt*vec2(.5,-.5);
			depth = 1.;
		} else {
			vec2 slab = metres/2.24;
			color *= .32+3.45*texture(cement,slab).rgb;
			rough = .79;
			if (d<92.) {
				bump = texture(cement_n,slab).rgb;
				arm = texture(cement_arm,slab).rg;
				rough = mix(rough,clamp(arm.g,.36,.96),close_up);
			}
			float coat = world_film.y*max(top,.18);
			rough *= 1.-.41*coat;
			color *= 1.-.29*coat;
			depth = .78;
		}
	}
	// Only low-roughness pools see the sky grazing along the street.
	float sheen = (1.-smoothstep(.11,.34,rough))*close_up;
	float facing = clamp(dot(VIEW,NORMAL)+.22*(bump.x-.5),0.,1.);
	EMISSION = mix(horizon,zenith,facing)*sheen*.084*(1.-facing);
	ALBEDO = color;
	AO = mix(1.,arm.r,close_up);
	METALLIC = alloy;
	ROUGHNESS = rough;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = depth*close_up;
}
