shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://native/environment/conditions.gdshaderinc"

uniform float local_seconds;
varying flat vec4 tint;
varying flat float powder;
varying flat float ripple;

void vertex() {
	float t = local_seconds-INSTANCE_CUSTOM.x;
	float kind = INSTANCE_CUSTOM.y;
	float seed = INSTANCE_CUSTOM.z;
	float force = INSTANCE_CUSTOM.w;
	float v = (.68+.59*seed)*(.65+.61*force);
	ripple=step(3.5,kind);
	bool clump = kind>2.5 && kind<3.5;
	bool drain = kind>1.5 && kind<2.5;
	powder = (kind>.5 && kind<1.5) ? 1. : 0.;
	float drop_m = seed;
	if (drain) seed = fract(float(INSTANCE_ID)*.75487766);
	float launch = 1.+seed;
	float arrival = drain ? (sqrt(launch*launch+19.62*drop_m)-launch)/9.81 : 0.;
	float life = drain ? arrival+.18 : mix(2.*v/9.81,.56+.25*seed,powder);
	if(ripple>.5)life=.21+.11*seed;
	float age = t/life;
	vec3 p = MODEL_MATRIX[3].xyz;
	vec2 span = vec2(.008,.023)*(.8+.56*seed);
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	if (age<0. || age>=1.) {
		POSITION = vec4(2.,2.,2.,1.);
		tint = vec4(0.);
	} else {
		float a = 6.28318*seed+powder*age*2.4;
		vec2 spread = vec2(cos(a),sin(a));
		if (ripple>.5) {
			float diameter=.024+.21*age;
			p+=vec3(VERTEX.x,0.,VERTEX.y)*diameter;
			span=vec2(0.);
		} else if (clump) {
			p.y += .019+v*t-4.905*t*t;
			p.xz += spread*(.41+seed*.53)*t;
			span = vec2(.021,.014)*(.66+seed);
		} else if (drain) {
			float flight = min(t,arrival);
			p.y -= launch*flight+4.905*flight*flight;
			p.xz += .024*spread+world_wind*.006*flight*flight;
			if (t<arrival) {
				span = vec2(.009,min(.087+.14*age,2.*(drop_m-launch*t-4.905*t*t)));
				up = vec3(0.,1.,0.);
			} else {
				float splash = t-arrival;
				p.y += .012+splash*(.9-4.905*splash);
				p.xz += spread*(.49+.57*seed)*splash;
				span = vec2(.015,.026);
			}
		} else if (powder>.5) {
			p.y += .045+age*(.26+.18*seed)+.05*sin(5.*age);
			float vortex = world_film.w*force;
			p.xz += (spread*(.37+.56*vortex)+world_wind*.142)*t;
			p.y += .225*age*vortex;
			span = vec2(.12+age*.48,.083+age*.24);
		} else {
			p.y += .016+v*t-4.905*t*t;
			p.xz += (spread*(.38+seed*.58)+world_wind*.023)*t;
		}
		p += INV_VIEW_MATRIX[0].xyz*VERTEX.x*span.x + up*VERTEX.y*span.y;
		POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
		float opacity = smoothstep(0.,.08,age)*(1.-smoothstep(drain ? .84 : .37,1.,age));
		float shade = p.x>15000. ? .32 : 1.;
		tint = vec4(vec3(.56,.68,.78)*shade,opacity*mix(.59,.205,powder)*sqrt(force));
	}
}
void fragment() {
	vec2 q = UV*2.-1.;
	float soft = 1.-smoothstep(.025,1.,dot(q,q));
	if(ripple>.5) {
		float d=length(q);
		soft=.63*(1.-smoothstep(.03,.18+fwidth(d),abs(d-.69)));
	}
	ALBEDO = tint.rgb;
	ALPHA = tint.a*soft*mix(1.,soft,powder);
}
