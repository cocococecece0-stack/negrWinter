shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D liner_diff : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D liner_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D liner_orm : filter_linear_mipmap_anisotropic;
uniform int profile=1; // 1 Meridian S, 2 Pacific GT
uniform float kmh=0.0;
uniform float fuel=1.0;
uniform vec4 seat_tint : source_color = vec4(0.);
uniform bool close_detail=true;
varying vec3 cabin_point;
varying float mirror_plane;
void vertex(){
	cabin_point=VERTEX;
	// Existing inner door islands. Work in hinge-local coordinates so the
	// mirror keeps its finish as the door opens. No extra viewport on Mobile.
	float outer=profile==1 ? .955 : .873;
	float centre=profile==1 ? 1.048 : 1.008;
	mirror_plane=step(outer,abs(VERTEX.x))*step(abs(VERTEX.y-centre),.073)
		*step(.84,NORMAL.z)*step(VERTEX.z,-.32);
}
// Existing CARLA liner maps provide the real upholstery, metal and UV layout.
// This fine stipple is analytic; no separate texture, no lighting pass.
float fade_line(float v,float width,float aa){
	return 1.0-smoothstep(max(0.0,width-aa),width+aa,abs(v));
}
vec3 dial(vec2 p,float value,float warm,float fuel_dial){
	float r=length(p);
	float aa=clamp(length(fwidth(p)),0.012,0.14);
	float a=atan(p.x,p.y);
	float span=2.23;
	float arc=1.0-smoothstep(span,span+0.055,abs(a));
	float phase=(a+span)/(2.0*span);
	float minor=fade_line(fract(phase*24.0+0.5)-0.5,0.1,aa*3.0)*smoothstep(0.74,0.8,r)*(1.0-smoothstep(0.9,0.95,r));
	float major=fade_line(fract(phase*6.0+0.5)-0.5,0.085,aa*0.75)*smoothstep(0.62,0.70,r)*(1.0-smoothstep(0.91,0.96,r));
	float angle=mix(-span,span,clamp(value,0.0,1.0));
	vec2 dir=vec2(sin(angle),cos(angle));
	float needle=fade_line(dot(p,vec2(dir.y,-dir.x)),0.032,aa)*smoothstep(-0.14,-0.08,dot(p,dir))*(1.0-smoothstep(0.60,0.75,dot(p,dir)));
	float hub=1.0-smoothstep(0.097,0.132,r);
	float rim=fade_line(r-0.96,0.019,aa);
	vec3 low=vec3(0.022,0.026,0.030);
	vec3 light=mix(vec3(.62,.68,.70),vec3(.90,.43,.105),warm);
	float marks=max(minor*0.54,major)*arc;
	vec3 result=low+rim*vec3(.15,.16,.16)+light*marks;
	result+=mix(vec3(.84,.22,.08),vec3(.95,.43,.12),warm)*needle;
	result+=hub*vec3(.14,.13,.11);
	// The little reservoir gauge is real fuel fraction, not invented RPM.
	if(fuel_dial>0.5){
		float level=step(clamp((p.x+.23)/.46,0.,1.),value);
		result+=step(abs(p.y+0.38),0.035)*step(abs(p.x),0.23)*level*light*0.6;
	}
	return result;
}
const int digits[10]=int[10](63,6,91,79,102,109,125,7,127,111);
float digit(vec2 p,int value){
	float aa=clamp(length(fwidth(p)),.025,.22);
	vec2 a=abs(p);
	float top=fade_line(p.y-.77,.075,aa)*(1.-smoothstep(.32,.42,a.x));
	float bottom=fade_line(p.y+.77,.075,aa)*(1.-smoothstep(.32,.42,a.x));
	float middle=fade_line(p.y,.075,aa)*(1.-smoothstep(.32,.42,a.x));
	float right=fade_line(p.x-.46,.075,aa);
	float left=fade_line(p.x+.46,.075,aa);
	float upper=smoothstep(.08,.19,p.y)*(1.-smoothstep(.61,.72,p.y));
	float lower=smoothstep(.08,.19,-p.y)*(1.-smoothstep(.61,.72,-p.y));
	int n=digits[clamp(value,0,9)];
	return max(max(max(float(n&1)*top,float((n>>1)&1)*right*upper),max(float((n>>2)&1)*right*lower,float((n>>3)&1)*bottom)),max(max(float((n>>4)&1)*left*lower,float((n>>5)&1)*left*upper),float((n>>6)&1)*middle));
}
void fragment(){
	if(!close_detail){
		ALBEDO=vec3(.041,.044,.046);
		ROUGHNESS=.82;
	}else{
		vec3 pigment=texture(liner_diff,UV).rgb;
		vec3 orm=texture(liner_orm,UV).rgb;
		vec3 relief=texture(liner_normal,UV).rgb;
		float metal=clamp(orm.b,0.,1.);
		float matte=1.-smoothstep(.13,.63,metal);
		float classic=profile==1 ? 1.0 : 0.0;
		vec3 p=cabin_point;
		// Keep the genuine donor colours and etched controls. Only the
		// dielectric finish changes; metallic accents retain their material.
		float rough_target=mix(.69,.86,classic);
		ALBEDO=pigment*(.96+.08*orm.r);
		// Leave gauges, glass, hard switches and the brightwork intact.
		float textile=matte*smoothstep(.37,.74,orm.g)*seat_tint.a;
		ALBEDO=mix(ALBEDO,seat_tint.rgb*(.19+.81*dot(pigment,vec3(.21,.72,.07))),textile*.68);
		METALLIC=mix(metal,.85,smoothstep(.38,.89,metal)*.8);
		ROUGHNESS=mix(clamp(orm.g,.24,.91),rough_target,matte*.86);
		SPECULAR=mix(.36,.28,matte);
		AO=mix(.58,1.,orm.r);
		// Chassis-local micro relief stays on the same panel as the wheels
		// and doors turn. Derivative fade avoids noisy distant upholstery.
		vec2 q=p.xy+vec2(p.z*.63,p.z*.48);
		float foot=max(fwidth(q.x),fwidth(q.y));
		float micro=1.-smoothstep(.0015,.0055,foot);
		vec2 pebble=vec2(sin(q.x*871.+sin(q.y*511.)*2.1),cos(q.y*793.+cos(q.x*619.)*2.0));
		NORMAL_MAP=vec3(clamp(relief.xy+pebble*.048*micro*matte,vec2(.04),vec2(.96)),relief.z);
		NORMAL_MAP_DEPTH=mix(.64,.8,classic);
		// The Pacific has a sewn seam on the actual passenger dashboard;
		// the band lies in the source mesh's measured front dash section.
		if(profile==2 && p.x>.22 && p.x<.68 && p.z<-.47 && p.z>-.65 && p.y>.77){
			float aa=clamp(fwidth(p.y),.0005,.004);
			float seam_y=.881+.009*sin((p.x-.32)*5.2);
			float seam=fade_line(p.y-seam_y,.0019,aa);
			float thread=fade_line(p.y-seam_y-.004,.0011,aa)*(1.-smoothstep(.30,.42,abs(fract(p.x*90.)-.5)));
			ALBEDO=mix(ALBEDO,vec3(.012,.015,.017),seam*.74);
			ALBEDO=mix(ALBEDO,vec3(.23,.25,.25),thread*.86);
		}
		// The source cluster UV islands are calibrated from the production
		// mobile and PC trims, not a screen overlay or backdrop. Replacing
		// ONLY their old baked needles gives the live speed and actual fuel.
		vec2 uv=UV*1024.;
		if(p.x<-.17 && p.x>-.61 && p.y>.80 && p.y<1.10 && p.z<-.46 && p.z>-1.10){
			vec2 a;vec2 b;
			if(profile==1){
				a=vec2(uv.y-478.,uv.x-255.)/28.;
				b=vec2(uv.y-560.,uv.x-255.)/28.;
			}else{
				a=vec2(245.-uv.x,uv.y-862.)/vec2(27.5,24.);
				b=vec2(141.5-uv.x,uv.y-862.)/vec2(27.5,24.);
			}
			float da=1.-smoothstep(.985,1.10,length(a));
			float db=1.-smoothstep(.985,1.10,length(b));
			vec3 lamp=dial(a,kmh/240.,classic,0.)*da+dial(b,fuel,classic,1.)*db;
			float mask=max(da,db);
			ALBEDO=mix(ALBEDO,vec3(.016,.019,.022)+lamp*.25,mask);
			EMISSION+=lamp*(profile==2?.83:.58)*mask;
			ROUGHNESS=mix(ROUGHNESS,.44,mask);
			METALLIC*=1.-mask;
			if(profile==2){
				vec2 s=vec2(194.-uv.x,uv.y-862.);
				float panel=(1.-smoothstep(14.5,17.5,abs(s.x)))*(1.-smoothstep(12.,14.,abs(s.y)));
				int speed=int(clamp(kmh,0.,999.));
				vec2 at=vec2(s.x/5.,s.y/7.);
				float readout=max(digit(at+vec2(1.6,0.),speed/100)*step(100.,kmh),max(digit(at,speed/10%10)*step(10.,kmh),digit(at-vec2(1.6,0.),speed%10)));
				ALBEDO=mix(ALBEDO,vec3(.018,.024,.027),panel);
				EMISSION+=vec3(.73,.70,.58)*readout*panel*.79;
			}
		}
		if(mirror_plane>.01){
			float lens=smoothstep(.06,.85,mirror_plane);
			// Existing sky / reflection probes supply the environment.
			// Rake the outer edge. There is no second camera or baked street.
			float grazing=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),4.);
			float border=smoothstep(.046,.067,abs(p.y-(profile==2?1.008:1.048)));
			vec3 glass=mix(vec3(.32,.375,.422),vec3(.52,.575,.61),grazing);
			ALBEDO=mix(ALBEDO,glass*(1.-.42*border),lens);
			METALLIC=mix(METALLIC,.9,lens);
			ROUGHNESS=mix(ROUGHNESS,.072+.08*border,lens);
			NORMAL_MAP_DEPTH*=1.-lens;
		}
	}
}
