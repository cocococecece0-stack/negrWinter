shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_mix,shadows_disabled;
#include "res://assets/rendering_v4/accents.gdshaderinc"
uniform vec2 rain_wind;
uniform vec3 eye_speed;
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
		// A fixed exposure in seconds. Project relative velocity into the
		// camera plane, retaining true perspective and depth testing.
		float d=length(p-CAMERA_POSITION_WORLD);
		vec3 relative=vec3(rain_wind.x*.41,-11.7,rain_wind.y*.41)-eye_speed;
		vec2 projection=vec2(dot(relative,right),dot(relative,up));
		float speed=length(projection);
		vec2 axis=projection/max(.01,speed);
		if(speed<.01)axis=vec2(0.,1.);
		vec3 along=right*axis.x+up*axis.y;
		vec3 across=right*axis.y-up*axis.x;
		float px=2.*d/max(1.,VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1]));
		float width=max(extent,1.41*px);
		float trail=min(d*.092,.014+speed*mix(.008,.015,smoothstep(.007,.015,extent)));
		puff.w*=smoothstep(.68,1.49,d)*sqrt(extent/width);
		up=along*max(width,trail);
		right=across*width;
		extent=1.;
	} else if(puff.y==6.) {
		float d=length(p-CAMERA_POSITION_WORLD);
		float wobble=sin(puff.x*6.3+float(INSTANCE_ID)*2.77);
		extent=min(extent,d*.025);
		right*=1.04+.22*wobble;
		up*=.84-.17*wobble;
		puff.w*=smoothstep(.68,1.38,d);
	} else if(puff.y==7. || puff.y==8.) {
		float d=length(p-CAMERA_POSITION_WORLD);
		extent=min(extent,d*.012);
		up*=1.12;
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
	if(puff.y==6.) {
		mist=1.-smoothstep(.12,.96,dot(uv,uv)+.12*uv.x*uv.y);
		ALBEDO=mix(sky_tint,vec3(.885,.893,.917),.78)+spill;
	}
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
