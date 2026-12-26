shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float age;
varying float mode;
varying vec3 pigment;

void vertex() {
	float u=clamp((VERTEX.x+15.)/43.,0.,1.);
	float theta=age*1.32-u*6.25+3.75;
	float amp=.38+u*u*5.8;
	float trail=max(0.,VERTEX.x-26.);
	float dive=sin(theta)*amp+trail*.22*sin(theta-.094*trail);
	float slope=cos(theta)*amp*(-6.25/43.)+sin(theta)*11.6*u/43.;
	float flex=UV2.x;
	float flap=sin(age*1.33-.98*flex-.62)*.32*flex;
	float whisker=COLOR.a;
	float wave=sin(age*2.2-whisker*7.)*whisker;
	// Keep filaments and gold details visible at city scale.
	float dist=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
	VERTEX+=NORMAL*smoothstep(26.,110.,dist)*.053*step(2.5,UV2.y)*(1.-.7*UV.x);
	VERTEX.y+=abs(VERTEX.z)*flap+wave*1.23+dive;
	VERTEX.z+=wave*sign(VERTEX.z)*.86+.75*u*sin(theta-.83);
	NORMAL.x-=slope*NORMAL.y;
	NORMAL.z-=flap*sign(VERTEX.z)*NORMAL.y;
	NORMAL=normalize(NORMAL);
	pigment=COLOR.rgb;
	mode=UV2.y;
}

void fragment() {
	// Pigment lives in UV space, not view space: the real sky and key light
	// supply the moving reflection. Only the photophores emit their own light.
	vec3 n=normalize(NORMAL);
	if (dot(n,VIEW)<0.) n=-n;
	NORMAL=n;
	float grazing=pow(1.-max(0.,dot(n,VIEW)),2.7);
	float u=UV.x, w=UV.y;
	float pulse=.5+.5*cos(age*2.1-u*14.);
	vec3 pearl=mix(vec3(.06,.39,.56),vec3(.3,.12,.53),.5+.5*cos(9.*grazing-8.*u+7.*w));
	vec3 c=pigment;
	vec3 emission=vec3(0.);
	ROUGHNESS=.42;
	METALLIC=.08;
	SPECULAR=.58;
	if (mode<.5) {
		float flank=abs(w*2.-1.);
		float throat=1.-smoothstep(.29,.47,flank);
		float y=w*33.;
		float x=u*58.+.5*mod(floor(y),2.);
		float q=fract(y)-.5;
		float sc=fract(x+.82*q*q);
		float visible_detail=1.-smoothstep(.29,.85,max(fwidth(u)*58.,fwidth(w)*33.));
		float ribs=.72+.28*abs(sin(w*84.+u*2.3));
		c*=mix(1.,.78+.22*sc+.09*smoothstep(.75,.94,sc),visible_detail);
		c=mix(c,c*ribs,throat*visible_detail)+pearl*grazing*.20;
		ROUGHNESS=.36+visible_detail*(.12*sc+.04*throat);
		float line=flank-.454-.042*sin(11.*u);
		float aa=max(fwidth(line),.0038);
		float seam=1.-smoothstep(aa*.3,aa*1.8+.004,abs(line));
		float spots=smoothstep(.56,.9,cos(117.*u))*exp(-2050.*pow(abs(line-.049),2.));
		emission=vec3(.12,.90,1.)*(seam+spots)*(.48+.58*pulse)*smoothstep(.05,.23,u);
	} else if (mode<1.5) {
		float pleat=.5+.5*cos(w*31.416+.8*sin(4.*u));
		c*=.68+.32*pleat;
		c+=pearl*(.093+.28*grazing)*pow(max(u,0.),1.45);
		emission=vec3(.12,.68,.71)*(.16+.36*pulse)*smoothstep(.90,.99,u);
		ROUGHNESS=.28+.15*pleat;
	} else if (mode>2.5) {
		emission=c*(.62+.57*pulse);
		ROUGHNESS=.26;
	} else {
		METALLIC=.71;
		ROUGHNESS=.3;
	}
	ALBEDO=OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(1.75));
	EMISSION=emission;
}
