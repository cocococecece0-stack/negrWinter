shader_type spatial;
// Only used while it rains and the viewport has no screen-space reflections.
// Street and optional raised deck, one colour tap, no depth copy, no new lights or shadow casters.
render_mode unshaded, depth_draw_never, fog_disabled, shadows_disabled;
#define XH_COLOR_ONLY
#include "res://native/xinhai_surfaces/screen_ray.gdshaderinc"
#include "res://native/xinhai_surfaces/weather.gdshaderinc"
#include "res://native/xinhai_surfaces/ripples.gdshaderinc"
varying vec2 place;

// Cell footprints set a parallax distance. The colour is always from the
// current camera. Intersect the visible approach to the next 26 x 20 m lot.
float lot_near(vec2 p, vec2 dir, vec2 center) {
	vec2 d = center-p;
	vec2 radius = vec2(13.,10.);
	vec2 t0 = (d-radius)*dir;
	vec2 t1 = (d+radius)*dir;
	vec2 a = min(t0,t1);
	vec2 b = max(t0,t1);
	float enter = max(a.x,a.y);
	return min(b.x,b.y) > max(.0,enter) && enter>.08 ? enter : 70.;
}

float street_distance(vec2 p, vec3 ray) {
	vec2 cell = xh_cell(p);
	float z = abs(p.y)<50. ? 35. : 26.;
	vec2 inv = mix(vec2(-1.),vec2(1.),step(vec2(0.),ray.xz))/max(vec2(.001),abs(ray.xz));
	float t = min(lot_near(cell,inv,vec2(26.,z)),lot_near(cell,inv,vec2(-26.,z)));
	t = min(t,min(lot_near(cell,inv,vec2(26.,-z)),lot_near(cell,inv,vec2(-26.,-z))));
	// Use the real shed line and the inner edge of the tea house.
	if (abs(p.x)<46. && abs(abs(p.y)-300.)<14.){
		float opening = p.y>0. ? 3.7 : 5.24;
		float row = (sign(ray.z)*opening-cell.y)*inv.y;
		if (row>.12 && row*ray.y<5.9) t = min(t,row);
	}
	// At a grazing angle pick up the actual rail before the distant bank.
	if (z == 35. && abs(p.y)>10.2 && p.y*ray.z<0.) {
		float rail = (abs(p.y)-10.2)*abs(inv.y);
		float x = cell.x+ray.x*rail;
		float weight = smoothstep(3.9,4.4,abs(x)) * (1.-smoothstep(.85,1.29,rail*ray.y));
		t = mix(t,min(t,rail),weight);
	}
	return min(t,44.);
}

void vertex() {
	place = (MODEL_MATRIX[3].xz-vec2(12000.,0.))+(mat3(MODEL_MATRIX)*VERTEX).xz;
}

void fragment() {
	float d = length(VERTEX);
	float pixel = length(fwidth(place));
	vec2 cell = abs(xh_cell(place));
	if (world_film.y<.13 || d>23. || (abs(place.y)<10. && cell.x>4.)) discard;
	vec4 site = street_site(place);
	if (site.w<.4) discard;
	vec2 wet = xh_wetness(place,site.z,site.w,.0,world_film.y);
	if (wet.y<=.01) discard;
	float detail = 1.-smoothstep(.017,.107,pixel);
	vec2 ripple = impact(place*2.98,TIME*1.99)*(.18*detail*world_film.x);
	vec2 fine = capillaries(place*2.6,TIME,pixel*2.6,false);
	vec2 tilt = ripple+(.084+.074*world_film.w)*fine;
	vec3 n = normalize(vec3(-tilt.x,1.,-tilt.y));
	vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
	vec3 ray = reflect(-eye,n);
	float f = .02037+.97963*pow(1.-clamp(dot(eye,n),0.,1.),5.);
	float travel = street_distance(place,ray);
	vec4 hit = project_scene(VERTEX,mat3(VIEW_MATRIX)*ray,PROJECTION_MATRIX,travel);
	float fade = (1.-smoothstep(14.,23.,d))*smoothstep(.02,.065,ray.y);
	ALBEDO = hit.rgb;
	ALPHA = fade*hit.a*wet.y*f;
}
