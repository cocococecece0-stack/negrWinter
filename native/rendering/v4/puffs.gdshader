shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix,shadows_disabled;
#include "res://assets/rendering_v4/accents.gdshaderinc"
varying flat vec4 puff;
void vertex() {
	puff=INSTANCE_CUSTOM;
	vec3 p=MODEL_MATRIX[3].xyz;
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	vec3 up=INV_VIEW_MATRIX[1].xyz;
	float t=puff.x;
	float extent=puff.z;
	if(puff.y==5.) {
		right*=.094;
		up=normalize(vec3(.132,-1.,.01))*1.97;
	} else if(puff.y==4.) {
		up*=.36;
		right*=1.5;
	} else {
		right*=1.13+.61*t;
		up*=.81+.91*t;
	}
	p+=extent*(right*VERTEX.x+up*VERTEX.y);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
}
void fragment() {
	vec2 uv=2.*UV-1.;
	float mist=clamp(1.-dot(uv,uv),0.,1.);
	if(puff.y==3.) mist*=smoothstep(.42,.82,dot(uv,uv));
	ALBEDO=puff.y==4. ? RV_GOLD : (puff.y==1. ? RV_MIST*.57 : RV_MIST);
	ALPHA=mist*mist*puff.w*smoothstep(.0,.09,puff.x)*(1.-smoothstep(.18,1.,puff.x));
}
