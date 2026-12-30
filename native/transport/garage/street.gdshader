shader_type spatial;
render_mode cull_disabled;
uniform sampler2D liner : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform vec3 paint : source_color;
uniform vec4 wheel; // front z, rear z, radius, half track
uniform vec4 fit; // uniform scale, longitudinal centering, direction, half length
uniform float roll;
uniform float slide;
uniform bool inside;
uniform float turn;
uniform float wheel_angle;
uniform float braking;
uniform float reverse;
uniform float snow;
uniform float rain;
uniform float lamps = 0.86;
varying vec3 p;
varying flat float finish;

void vertex() {
	finish = floor(UV2.x*20.0);
	if (abs(UV2.y-0.5)>0.21) {
		bool steer = UV2.y<0.5;
		vec3 hub = vec3(sign(VERTEX.x)*wheel.w,wheel.z,steer?wheel.x:wheel.y);
		float s=sin(-roll),c=cos(roll);
		mat2 spin = mat2(vec2(c,s),vec2(-s,c));
		VERTEX -= hub;
		VERTEX.yz=spin*VERTEX.yz;
		NORMAL.yz=spin*NORMAL.yz;
		TANGENT.yz=spin*TANGENT.yz;
		BINORMAL.yz=spin*BINORMAL.yz;
		if (steer) {
			float a=wheel_angle;
			mat2 yaw=mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)));
			VERTEX.xz=yaw*VERTEX.xz;
			NORMAL.xz=yaw*NORMAL.xz;
			TANGENT.xz=yaw*TANGENT.xz;
			BINORMAL.xz=yaw*BINORMAL.xz;
		}
		VERTEX += hub;
	}
	if (abs(UV2.y-.38)<.025) {
		VERTEX.x+=smoothstep(.0,.20,slide)*.17;
		VERTEX.z+=smoothstep(.20,1.,slide)*1.39;
	}
	VERTEX.z -= fit.y;
	VERTEX *= fit.x;
	p=VERTEX;
	VERTEX.xz *= fit.z;
	NORMAL.xz *= fit.z;
	TANGENT.xz *= fit.z;
	BINORMAL.xz *= fit.z;
}
void fragment() {
	float k=finish;
	vec3 base=vec3(.032,.038,.049);
	float r=.67;
	float m=.12;
	if (k<.5) {
		base=paint; m=.59; r=.255;
	} else if(k>9.) {
		float slot=k-10.;
		vec2 uv=(clamp(UV,vec2(.009),vec2(.991))+vec2(mod(slot,4.),floor(slot*.25)))*vec2(.25,.5);
		vec3 arm=texture(orm,uv).rgb;
		base=texture(liner,uv).rgb;
		NORMAL_MAP=texture(grain,uv).rgb;
		AO=arm.r;
		r=clamp(arm.g,.17,.96);
		m=arm.b;
	} else if(k==2.) {
		if (inside) { discard; }
		base=vec3(.041,.089,.133)*(1.0+.35*max(p.y-.87,0.));
		m=.38; r=.133;
	} else if(k==5.) {
		base=vec3(.019,.022,.024); m=.015; r=.856;
	} else if(k==6.) {
		base=vec3(.43,.48,.52); m=.77; r=.336;
	}
	// Use the source light masks where present. Earlier CARLA assets have
	// some lamps merged into the grille or hatch trim.
	bool outer=abs(p.x)>.49 && abs(p.z)>fit.w*.864 && p.y>.54 && p.y<.727 && k!=5.;
	if (k==3. || k==4. || (outer && k==1.)) {
		bool front=k==3. || (k!=4. && p.z<0.);
		base=front ? vec3(.49,.57,.58) : vec3(.37,.012,.009);
		EMISSION=front ? vec3(.87,.84,.67)*lamps : vec3(.92,.02,.008)*(.17+1.86*braking)+vec3(.65)*reverse;
		if (turn>.5 && p.x<0.) EMISSION=vec3(2.,.54,.026);
		r=.15;
	}
	float dust=snow*.20*(1.-smoothstep(.19,.69,p.y))*(1.-rain);
	ALBEDO=mix(base,vec3(.32,.35,.38),dust);
	METALLIC=m;
	ROUGHNESS=mix(r,max(.095,r*.64),rain)+dust*.1;
}
