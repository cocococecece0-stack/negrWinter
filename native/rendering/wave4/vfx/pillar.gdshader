shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled;
uniform float intensity;
varying flat vec2 key;
varying flat float distance_m;
void vertex(){
	vec3 lamp=MODEL_MATRIX[3].xyz;
	key=fract(lamp.xz*vec2(.373,.496));
	distance_m=distance(lamp,INV_VIEW_MATRIX[3].xyz);
	vec3 axis=normalize(vec3(INV_VIEW_MATRIX[0].x,.00001,INV_VIEW_MATRIX[0].z));
	vec3 point=lamp+axis*VERTEX.x*(.68+key.y*.41)+vec3(0.,(VERTEX.y+.37)*(6.78+2.61*key.x),0.);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.);
}
void fragment(){
	float dist=distance_m;
	float x=abs(UV.x-.5)*2.;
	float shimmer=sin(19.*UV.y+key.x*15.)*cos(11.*UV.y+key.y*9.);
	float shaft=(1.29*exp(-9.4*x)+.29*exp(-2.7*x))*(.87+.13*shimmer);
	float taper=smoothstep(.0,.57,UV.y)*(1.-smoothstep(.87,1.,UV.y));
	// A small lantern core, then a narrower reflection in ice crystals.
	vec2 uv=vec2(x,(UV.y-.87)*17.);
	shaft+=1.72*exp(-8.*dot(uv,uv))+.22*exp(-1.52*dot(uv,uv));
	ALBEDO=mix(vec3(.896,.772,.682),vec3(1.,.54,.209),.56+.41*UV.y)*shaft;
	ALPHA=intensity*taper*(1.-x*x)*smoothstep(2.,6.,dist)*(1.-smoothstep(19.,31.,dist));
}
