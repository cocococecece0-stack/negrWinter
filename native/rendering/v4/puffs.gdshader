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
	if(puff.y==10.) {
		right*=1.66+.79*t;
		up*=.294+.551*t;
	} else if(puff.y==5.) {
		// Keep a world-space exposure streak readable at mobile pixel pitch.
		right*=.143;
		up=normalize(vec3(.132,-1.,.01))*2.38;
	} else if(puff.y==7. || puff.y==8.) {
		up*=1.15;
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
	if(puff.y==5.) {
		// A narrow core with tapered ends, not squared circular coverage
		// which made the already subpixel streak effectively disappear.
		mist=(1.-smoothstep(.10,.95,abs(uv.x)))*(1.-smoothstep(.39,1.,abs(uv.y)));
		ALBEDO=vec3(.66,.76,.88);
	}
	if(puff.y==6.) ALBEDO=vec3(.89,.832,.698);
	if(puff.y==7.) {
		float ring=smoothstep(.45,.82,length(uv))*(1.-smoothstep(.82,.994,length(uv)));
		float sparkle=exp(-23.*dot(uv+vec2(.29,.41),uv+vec2(.29,.41)));
		ALBEDO=mix(vec3(.2,.33,.39),vec3(1.,.807,.503),ring)+vec3(1.4)*sparkle;
		mist=clamp(mist*.61+ring+sparkle,0.,1.);
	}
	if(puff.y==10.) {
		mist*=.81+.17*sin(9.*uv.x+3.*uv.y+4.*puff.x);
		ALBEDO=vec3(.359,.465,.517);
	}
	if(puff.y==9.) ALBEDO=vec3(1.13,.83,.21);
	float life=smoothstep(.0,.09,puff.x)*(1.-smoothstep(.18,1.,puff.x));
	ALPHA=mist*mist*puff.w*life;
	if(puff.y==5.) ALPHA=min(.78,mist*puff.w*life*1.38);
}
