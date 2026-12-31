shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled;
uniform float intensity;
void vertex(){
	vec3 lamp=MODEL_MATRIX[3].xyz;
	vec3 axis=normalize(vec3(INV_VIEW_MATRIX[0].x,.00001,INV_VIEW_MATRIX[0].z));
	vec3 point=lamp+axis*VERTEX.x*.89+vec3(0.,(VERTEX.y+.37)*7.2,0.);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.);
}
void fragment(){
	float dist=length(VERTEX);
	float x=abs(UV.x-.5)*2.;
	float shaft=exp(-6.*x)+.17*exp(-2.1*x);
	float taper=smoothstep(.0,.72,UV.y)*(1.-smoothstep(.86,1.,UV.y));
	ALBEDO=vec3(1.,.505,.162)*shaft;
	ALPHA=intensity*taper*(1.-x*x)*smoothstep(2.,6.,dist)*(1.-smoothstep(19.,31.,dist));
}
