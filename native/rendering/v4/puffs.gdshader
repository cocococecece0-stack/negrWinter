shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix,shadows_disabled;
#include "res://assets/rendering_v4/accents.gdshaderinc"
uniform vec2 rain_wind;
uniform vec3 sky_tint: source_color;
uniform vec4 lamps[3];
uniform vec3 colours[3];
varying flat vec3 spill;
varying flat vec4 puff;
void vertex() {
	puff=INSTANCE_CUSTOM;
	vec3 p=MODEL_MATRIX[3].xyz;
	vec3 right=INV_VIEW_MATRIX[0].xyz;
	vec3 up=INV_VIEW_MATRIX[1].xyz;
	float t=puff.x;
	float extent=puff.z;
	spill=vec3(0.);
	if(puff.y>=5. && puff.y<=8.){
		for(int k=0;k<3;k++){
			vec3 dp=p-lamps[k].xyz;
			spill+=colours[k]*lamps[k].w/(1.+.092*dot(dp,dp));
		}
	}
	if(puff.y==10.) {
		right*=1.66+.79*t;
		up*=.294+.551*t;
	} else if(puff.y==5.) {
		// Keep a world-space exposure streak readable at mobile pixel pitch.
		up=normalize(vec3(rain_wind.x*.115,-6.42,rain_wind.y*.115))*1.26;
		right*=.096;
	} else if(puff.y==7. || puff.y==8.) {
		up*=1.048;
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
#include "res://native/rendering/v4/drop.gdshaderinc"
void fragment(){
	vec2 uv=2.*UV-1.;
	float mist=clamp(1.-dot(uv,uv),0.,1.);
	if(puff.y==3.) mist*=smoothstep(.42,.82,dot(uv,uv));
	ALBEDO=puff.y==4. ? RV_GOLD : (puff.y==1. ? RV_MIST*.57 : RV_MIST);
	if(puff.y==5.) {
		// A narrow core with tapered ends, not squared circular coverage
		// which made the already subpixel streak effectively disappear.
		mist=(1.-smoothstep(.10,.95,abs(uv.x)))*(1.-smoothstep(.39,1.,abs(uv.y)));
		ALBEDO=mix(sky_tint,vec3(.735,.78,.805),.59)+spill;
	}
	if(puff.y==6.) ALBEDO=mix(sky_tint,vec3(.885,.893,.917),.78)+spill;
	if(puff.y==8.) ALBEDO=vec3(.69,.758,.88)+spill+.4*smoothstep(.2,.9,uv.y-uv.x);
	if(puff.y==7.) {
		vec4 lens=lens_sample(uv,mix(sky_tint,vec3(.76,.827,.9),.6)+spill);
		ALBEDO=lens.rgb;
		mist=sqrt(lens.a);
	}
	if(puff.y==10.) {
		mist*=.81+.17*sin(9.*uv.x+3.*uv.y+4.*puff.x);
		ALBEDO=vec3(.359,.465,.517);
	}
	if(puff.y==9.) ALBEDO=vec3(1.13,.83,.21);
	float life=smoothstep(.0,.09,puff.x)*(1.-smoothstep(.18,1.,puff.x));
	ALPHA=mist*mist*puff.w*life;
	if(puff.y==5.) ALPHA=min(.78,mist*puff.w*life*1.12);
}
