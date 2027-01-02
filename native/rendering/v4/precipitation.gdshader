shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform vec4 air; // rain, snow, column strength, current gust
uniform vec4 phase;
uniform vec4 frame; // exclusion, frozen, release, hail
uniform vec4 sky; // night, lightning, chronostorm, above
uniform vec3 velocity;
uniform vec4 ground;
uniform vec3 tint : source_color;
uniform vec4 lamps[3];
uniform vec3 colours[3];
uniform float sampling;
uniform float footprint=1.;
uniform float glazing;
varying flat vec4 drop;
varying flat vec3 pigment;
varying flat vec2 packet;
varying flat vec2 slant;

void vertex(){
	vec3 eye=INV_VIEW_MATRIX[3].xyz;
	vec4 seed=INSTANCE_CUSTOM;
	float band=floor(seed.w);
	float f=fract(seed.w);
	float snow=air.y/max(.01,air.x+air.y);
	float intensity=air.z;
	float wall=smoothstep(.43,.93,intensity);
	// Sleet contains individual heavy wet flakes AND fast liquid rain.
	float flake=smoothstep(f*.93,f*.93+.07,snow);
	float icy=max(flake,frame.w);
	float dust=step(14.5,band);
	float ground_hit=step(13.5,band)-dust;
	float mid=step(4.5,band);
	float outer=step(11.5,band);
	float rad=mix(mix(5.8,17.,mid),35.,outer);
	float height=rad*.58;
	if(ground_hit>.5){rad=6.;height=3.;}
	if(dust>.5){rad=mix(13.,44.,step(.4,f));height=rad*.46;}
	vec3 width=vec3(rad,height,rad)*2.;
	// Spatial modulo around the eye. A camera pan never rotates the rain.
	float scale=1.+.25*step(.48,f);
	vec3 drift=phase.xyz*scale;
	if(dust>.5)drift.y*=.045;
	else if(ground_hit<.5){
		// Stable rate per seed, independent of varying front intensity.
		drift.y*=mix(.79,1.22,seed.y);
	}
	vec3 offset=width*(fract(seed.xyz+(drift-eye)/width+.5)-.5);
	float flap=phase.w*(1.42+seed.y)+f*51.;
	offset.xz+=vec2(cos(flap),sin(flap*.73))*(snow*.36+.028)*(.38+air.w);
	vec3 center=eye+offset;
	float splash_time=fract(phase.w*2.9+seed.z*11.);
	float valid=1.;
	if(ground_hit>.5){
		valid=step(.7,ground.y);
		center.xz=eye.xz+12.*(fract(seed.xy-floor(eye.xz)/12.)-.5)-fract(eye.xz);
		center.y=-(dot(ground.xz,center.xz)+ground.w)/max(.7,ground.y)+.026;
		center.y+=mix(.074*splash_time,.24+.08*sin(flap),snow);
	}
	float dist=length(center-eye);
	float rim=1.-smoothstep(rad*.77,rad,dist);
	float floor_gap=dot(ground.xyz,center)+ground.w;
	float gate=mix(1.,smoothstep(-.03,.18,floor_gap),step(.7,ground.y)*(1.-ground_hit));
	if(dust>.5 && f<.4 && snow>.3 && ground.y>.7){
		center.y+=.87-floor_gap;
		gate=1.;
	}
	float exclusion=smoothstep(frame.x,frame.x+mix(.6,2.,mid),dist);
	if(mid>.5 && ground_hit<.5)exclusion*=smoothstep(rad*.12,rad*.46,dist);
	float dissolve=valid*gate*rim*exclusion;
	// Most parcels lie outside the visible sphere or under the local floor.
	// Reject before billboard projection and per-lamp lighting.
	if(dissolve<.003 || ((ground_hit+dust)>.5 && (wall<=.0 || frame.y>=1.))){
		drop=vec4(0.);
		pigment=vec3(0.);
		packet=vec2(0.);
		slant=vec2(0.);
		POSITION=vec4(2.,2.,2.,1.);
	}else{
		vec3 up=INV_VIEW_MATRIX[1].xyz;
		vec3 right=INV_VIEW_MATRIX[0].xyz;
		vec3 fall=velocity+vec3(sin(flap)*.53,0.,cos(flap)*.62)*snow;
		vec2 projected=vec2(dot(fall,right),dot(fall,up));
		float speed=length(projected);
		vec2 axis=speed>.03 ? projected/speed : vec2(0.,1.);
		vec3 along=axis.x*right+axis.y*up;
		vec3 across=axis.y*right-axis.x*up;
		// Preserve pixel coverage on low-resolution screens instead of flickering
		// between a clipped needle and a solid white segment.
		float px=min(.007*dist,2.*dist/max(1.,VIEWPORT_SIZE.y*abs(PROJECTION_MATRIX[1][1])));
		float spot=mix(.009,.022,icy)*(.69+.76*f);
		float roundness=max(icy,frame.y);
		float streak=mix(.041,.321,wall)*clamp(speed/14.,.31,1.53)*(1.-.34*glazing);
		float w=max(px*(1.69+icy*.76)*sampling,spot*(1.02+.89*icy)+frame.y*.013);
		float h=w+(1.-roundness)*min(.119*dist,streak*(.48+.81*seed.x))+flake*min(.088,speed*.004);
		w*=1.-.23*glazing;
		float opacity=mix(.565,.80,icy)*mix(.63,1.,intensity)*(.6+.4*f);
		opacity*=mix(1.,.87,mid)*mix(1.,.71,outer);
		// Bundles are bounded world-space parcels, aligned to relative wind
		// at independent depths. Their physical width never follows the lens.
		packet=vec2(f,seed.z);
		slant=axis;
		if(band>=8. && band<14.){
			// Limit the angular footprint as the camera travels through a
			// packet. Pack the same 28 flecks closer on a smaller rectangle.
			float span=min(dist*.228,rad*mix(.112,.165,seed.y))*sampling*footprint;
			w=span;
			h=span*.92;
			opacity=(.57+.36*f)*(.44+.56*wall)*(1.-.41*outer)/footprint;
			// Turn the individual streaks, not their lattice. When the
			// vertical velocity reverses this preserves every bead's centre.
			along=up;
			across=right;
		}
		if(band<5.)opacity*=1.04+.14*flake;
		if(ground_hit>.5){
			across=right;
			along=up;
			float skimming=smoothstep(.8,7.,length(velocity.xz))*snow;
			// Project a ground-hugging tongue along the upwind street.
			vec3 trace=vec3(velocity.x,0.,velocity.z);
			across=mix(right,trace/max(.1,length(trace)),skimming);
			w=mix(.065+.153*splash_time,min(1.14+1.85*f,.46*dist),snow);
			h=mix(.095+.088*splash_time,.23+.14*f,snow);
			opacity=mix(.63*(1.-splash_time),.22,snow)*wall*(1.-frame.y);
		}
		if(dust>.5){
			across=right;
			along=up;
			w=footprint*min(.34*dist,rad*mix(.145,.248,snow));
			h=footprint*min(.41*dist,rad*mix(.268,.078,snow));
			opacity=(.235+.115*air.w)*wall*(1.-frame.y);
		}
		vec3 colour=mix(tint,vec3(.77,.808,.834),.49)*(.94+.13*flake-(.156+.134*flake)*sky.x);
		colour*=.79+.37*seed.y;
		colour+=vec3(.20,.23,.28)*glazing*step(.74,f);
		colour+=vec3(.77,.80,.95)*sky.y+vec3(.25,.101,.019)*sky.z;
		// Three existing luminous sockets. No particle lights or shadow passes.
		for(int i=0;i<3;i++){
			if(lamps[i].w<=.001) continue;
			vec3 delta=center-lamps[i].xyz;
			float r2=dot(delta,delta);
			float glint=lamps[i].w/(1.+.118*r2);
			float forward=max(.0,dot(delta,eye-center)/(max(.02,dist)*sqrt(.01+r2)));
			colour+=colours[i]*glint*(1.45+1.7*forward*forward);
			opacity+=glint*.24;
		}
		drop=vec4(min(.94,opacity)*dissolve,band,splash_time,roundness);
		pigment=colour;
		vec3 point=center+across*VERTEX.x*w+along*VERTEX.y*h;
		POSITION=drop.x>.003 ? PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.) : vec4(2.,2.,2.,1.);
	}
}
#include "res://native/rendering/v4/drop.gdshaderinc"
void fragment(){
	vec2 st=UV*2.-1.;
	float r=dot(st,st);
	float core=max(0.,1.-r);
	// Broken specular core along the wind vector, feathering towards
	// the trailing end. Frozen beads and flakes retain their round profile.
	float taper=mix(.72,1.27,smoothstep(-.88,.62,-st.y));
	float mask=core*(1.-.51*abs(st.x))*mix(taper,1.,drop.w);
	vec3 hue=pigment;
	if(drop.y>=8. && drop.y<14.){
		// Stagger rows and densities. No extra transparent triangles.
		vec2 cells=UV*vec2(5.+floor(4.*packet.x),3.+floor(3.*packet.y))+packet;
		cells.x+=.49*cells.y;
		vec2 key=floor(cells)+packet*16.;
		vec3 random=fract(key.xyx*vec3(.171,.113,.236));
		random+=dot(random,random.yzx+15.31);
		vec2 noise=fract((random.xy+random.yz)*random.zx);
		vec2 q=fract(cells)-.5+.57*(noise-.5);
		q.x-=q.y*.49;
		float radius=mix(.092,.167,drop.w)*(.74+.61*noise.x);
		float width=max(radius,.38*fwidth(cells.x-.49*cells.y));
		float tail=mix(.395,.127,drop.w)*(.62+.64*noise.y);
		vec2 oriented=vec2(dot(q,vec2(slant.y,slant.x)),dot(q,vec2(slant.x,-slant.y)));
		float d=length(oriented/vec2(width,max(tail,.46*fwidth(cells.y))));
		float coverage=1.-smoothstep(.13,1.,d);
		mask=(1.-smoothstep(.39,1.,r))*coverage*(.56+.44*noise.y);
		mask*=mix(.86,1.14,noise.x);
	}else if(drop.y==15. || (drop.y==14. && air.y>.16)){
		float gust=sin(st.x*4.1+phase.w*1.57+packet.x*13.);
		float fold=st.y+.24*gust+.12*st.x;
		float ribbon=exp(-7.*fold*fold)*(.91+.27*cos(st.y*18.-gust));
		float veil=.66+.18*sin(st.x*9.+st.y*3.+drop.z)+.13*cos(st.y*14.+drop.z);
		mask=core*mix(core*veil,.26*core+.73*ribbon,smoothstep(.15,.65,air.y));
	}else if(drop.y==14.){
		float jet=abs(st.x)-(.11+.53*drop.z);
		float crown=st.y-.41+.57*sin(3.14*drop.z);
		mask=core*(exp(-76.*jet*jet-16.*crown*crown)+.24*exp(-52.*(st.y-.42)*(st.y-.42)));
	}else if(frame.y>.01){
		vec4 lens=lens_sample(st,hue);
		hue=mix(hue,lens.rgb,frame.y);
		mask=mix(mask,lens.a,frame.y);
	}else{
		float shine=exp(-18.*dot(st+vec2(.17,.29),st+vec2(.17,.29)));
		mask*=.89+.26*shine+.015*drop.w;
		hue+=vec3(.18,.16,.12)*shine;
	}
	ALBEDO=hue;
	ALPHA=clamp(drop.x*mask,0.,.96);
}
