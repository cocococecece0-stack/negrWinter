#include "res://native/environment/conditions.gdshaderinc"
#include "res://native/environment/wakes.gdshaderinc"
#include "res://native/xinhai_surfaces/ripples.gdshaderinc"
#ifdef XH_TRACE
#include "res://native/xinhai_surfaces/screen_ray.gdshaderinc"
#endif

// Retained for the district's shared material API. No proxy buildings are
// reconstructed from these arrays. A miss sees only the actual sky colours.
uniform vec4 heights[9];
uniform vec4 rises[9];
uniform vec4 ferries = vec4(90.);
uniform bool full_detail = false;
uniform bool night = false;
uniform float rain = 0.;
uniform vec3 horizon : source_color = vec3(.94,.68,.50);
uniform vec3 zenith : source_color = vec3(.15,.26,.46);
varying vec3 canal;

// Project towards the embankment, the nearest crossing or the moving
// berth. Distances are in the same local metres as the streamed strips.
float canal_distance(vec2 p, vec3 ray, float boat, float cell) {
	float tx = (mod(-sign(ray.x)*p.x-4.12,100.)) / max(.015,abs(ray.x));
	float tz = (10.-p.y*sign(ray.z)) / max(.015,abs(ray.z));
	float crossing = min(tx, 74.);
	float bank = tz + smoothstep(2.35, 7.5, tz*ray.y) * 14.5 / max(.015,abs(ray.z));
	float t = mix(bank,crossing,1.-smoothstep(tz-.8,tz+.8,tx));
	if (cell >= -1. && cell <= 2. && abs(boat)<9.) {
		vec2 delta = vec2(26.+100.*cell,boat)-p;
		float along = dot(delta,ray.xz) / max(.05,dot(ray.xz,ray.xz));
		float off = length(delta - ray.xz*along);
		float berth = (1.-smoothstep(1.82,2.62,off))*step(.05,along);
		t = mix(t,min(t,max(.2,along-1.7)),berth*(1.-smoothstep(3.,4.,along*ray.y)));
	}
	return clamp(t,.15,74.);
}

// Counter-propagating wind waves with fixed phases across neighbouring
// strips. Vary the amplitudes, never the phase, when the wind turns.
// Peak displacement < 53 mm. The last two channels are dh/dx and dh/dz.
vec3 wind_swell(vec2 p, float time) {
	float drive = clamp(dot(world_wind,vec2(.906,.423))/14.,-1.,1.);
	vec2 k = vec2(1.48,.69);
	vec2 phase = vec2(dot(p,k))+vec2(-2.7,2.7)*time;
	vec2 amount = max(vec2(drive,-drive),vec2(0.))*(.009+.003*world_film.w);
	vec3 chop = vec3(dot(amount,sin(phase)),k*dot(amount,cos(phase)));
	return swell(p,time)*(1.+.25*world_film.x+.21*abs(drive))+chop;
}


void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz - vec3(12000.,0.,0.);
	canal = origin + mat3(MODEL_MATRIX) * VERTEX;
	vec2 eye = CAMERA_POSITION_WORLD.xz - vec2(12000.,0.);
	float active_wave = 1.-smoothstep(24.,42.,distance(eye, canal.xz));
	float h = wind_swell(canal.xz,TIME).x * active_wave * (1.-smoothstep(8.5,10.,abs(canal.z)));
	VERTEX.y += h / max(length(MODEL_MATRIX[1].xyz), .001);
	canal.y += h;
}

void fragment() {
	vec2 p = canal.xz;
	float dist = length(VERTEX);
	float pixel = length(fwidth(p));
	float bank = max(0., 10.-abs(p.y));
	float near_wave = 1.-smoothstep(24.,99.,dist);
	vec2 slope = wind_swell(p,TIME).yz;
	slope += capillaries(p,TIME,pixel,full_detail) * (1.+.46*world_film.x+.34*world_film.w+.026*min(length(world_wind),16.));
	float cell = floor(p.x*.01+.5);
	float open_water = 1.;
	float boat = ferries[int(clamp(cell+1.,0.,3.))];
	if (cell >= -1. && cell <= 2. && abs(boat)<9. && dist<44.) {
		vec2 delta = p - vec2(cell*100.+26.,boat);
		open_water = deck_exposure(delta,vec2(0.));
		vec2 hull = max(abs(delta)-vec2(1.68,1.88),vec2(0.));
		float r = length(hull);
		slope += sign(delta)*hull/max(r,.01) * (.047*exp(-.9*r)*sin(13.*r-TIME*4.3));
	}
	if (dist<28. && bank>.05) {
		vec2 wake = vec2(0.);
		for (int i=0;i<4;i++) {
			vec4 hit = surface_hits[i];
			if (hit.w<=0.) continue;
			wake += contact_slope(p,hit);
			if (bank<4.8) wake += bank_return(p,hit);
		}
		slope += wake*(1.-smoothstep(20.,28.,dist))*smoothstep(0.,.53,bank);
	}
	if (world_film.x > 0. && dist<37.) {
		float fade = 1.-smoothstep(.012,.064,pixel);
		slope += impact(p*1.23, TIME*1.38) * (.23*world_film.x*fade*open_water*rain_exposure(p));
	}
	// Quay suppresses the normal component. Tangential ripples remain.
	slope.y *= mix(.19,1.,smoothstep(.0,.62,bank));
	vec3 n = normalize(vec3(-slope.x*near_wave, 1., -slope.y*near_wave));
	vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
	vec3 ray = reflect(-eye,n);
	float cos_i = clamp(dot(eye,n),0.,1.);
	// Schlick, air -> liquid water (IOR 1.333). More sediment at the toe.
	float fresnel = .02037 + .97963*pow(1.-cos_i,5.);
	float depth = mix(.32, 2.85,smoothstep(.05,3.1,bank));
	float eddy = exp(-bank*.83)*(.5+.5*sin(p.x*.72+sin(p.y*1.36)+TIME*.18));
	depth *= 1.-.19*eddy;
	float path = depth / sqrt(.4372 + .5628*cos_i*cos_i);
	// Grazing rays into the quay receive little open sky. Limit the bright
	// horizon on screen exits, without reflecting fabricated colours.
	float aperture = mix(.23,1.,smoothstep(.015,.49,ray.y));
	vec3 incident = aperture * mix(horizon,zenith,smoothstep(.015,.71,ray.y));
#ifdef XH_TRACE
#ifndef XH_COLOR_ONLY
	vec2 projection_z = vec2(PROJECTION_MATRIX[2].z, PROJECTION_MATRIX[3].z);
	float behind = view_distance(SCREEN_UV, projection_z) + VERTEX.z;
	path = min(path, max(.0,behind / max(VIEW.z, .09)));
#endif
	if (dist < 80. && ray.y > .005) {
		vec3 direction = mat3(VIEW_MATRIX)*ray;
#ifdef XH_COLOR_ONLY
		vec4 hit = project_scene(VERTEX, direction, PROJECTION_MATRIX, canal_distance(p,ray,boat,cell));
#else
		vec4 hit = reflected_scene(VERTEX, direction, PROJECTION_MATRIX, full_detail);
		if (hit.a < .99 && full_detail) {
			// Thin silhouettes can fall between depth samples. Fill the
			// missing fraction with this frame's projected bank colour.
			vec4 bank_hit = project_scene(VERTEX,direction,PROJECTION_MATRIX,canal_distance(p,ray,boat,cell));
			incident = mix(incident,bank_hit.rgb,.81*bank_hit.a*(1.-smoothstep(48.,80.,dist)));
		}
#endif
		incident = mix(incident, hit.rgb, hit.a*(1.-smoothstep(48.,80.,dist)));
	}
#endif
	vec3 transmission = exp(-vec3(1.56,.81,.67)*path*(1.+.21*world_film.x+.26*eddy));
	vec3 deep = vec3(.009,.064,.069);
	vec3 bed = vec3(.079,.112,.081);
	float shade = .47+.53*smoothstep(.0,1.17,bank);
	ALBEDO = mix(deep,bed,transmission) * shade * (1.-fresnel);
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
	ROUGHNESS = .094 + .071*world_film.x + .098*(1.-near_wave) + .074*eddy;
	SPECULAR = .36;
	// Supply incident radiance to the BRDF, leaving specular highlights,
	// directional shadows and the environment's exposure in the engine.
	RADIANCE = vec4(incident, 1.);
#ifndef XH_TRACE
	// Fast path has no depth or colour copy. Intersect this moving
	// reflection ray with one real lamp in the near bank (LockIronwork /
	// TiedArch). The rail modules share the same four stations per side.
	if(dist<42. && abs(ray.z)>.055 && ray.y>.004){
		float t=(sign(ray.z)*9.71-p.y)/ray.z;
		float hit=p.x+ray.x*t;
		float bay=floor(hit*.01+.5);
		float local_x=hit-100.*bay;
		float station=sign(local_x)*(10.+11.*clamp(round((abs(local_x)-10.)/11.),0.,3.));
		vec2 offset=vec2(local_x-station,canal.y+ray.y*t-1.54);
		float radius=.235+min(.39,.021*t);
		float glint=1.-smoothstep(radius*.16,radius,dot(abs(offset),vec2(.60,.82)));
		float clear_span=step(0.,t)*(1.-smoothstep(16.,31.,t))*step(abs(bay),2.);
		clear_span*=step(4.2,(p.x-bay*100.)*sign(local_x));
		glint*=clear_span*open_water*(1.-smoothstep(25.,42.,dist));
		EMISSION+=vec3(.81,.437,.157)*fresnel*glint*(night ? .92 : .32);
	}
	// Low reflected sky gain on the mobile/GL fallback. Keep the main
	// specular term for traced surfaces and avoid a second world render.
	float facet=smoothstep(.0,.14,ray.y);
	EMISSION+=incident*vec3(.42,.76,.81)*fresnel*(.09+.23*facet)*near_wave;
#endif
}
