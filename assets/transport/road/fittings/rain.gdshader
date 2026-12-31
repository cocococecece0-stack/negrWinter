shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec3 hinge;
uniform float slope;
uniform float phase;
uniform float wet;
uniform float frost=0.0;
uniform vec2 deposits=vec2(0.);
varying vec3 point;
void vertex() {
	point=VERTEX;
}
// Age of the last crossing on either stroke of the physical blades.
// Blade runs from (-.428,.052) to (.05,.071) in its own XY plane.
float swept(vec2 p) {
	float r=length(p);
	float offset=asin(clamp(.069/max(.07,r),.0,1.))-.04;
	float a=atan(p.y,-p.x)-offset;
	float before=acos(clamp(1.-a/.557,-1.,1.));
	float age=min(mod(phase-before+TAU,TAU),mod(phase+before,TAU));
	return smoothstep(.068,.10,r)*(1.-smoothstep(.417,.431,r))*
		smoothstep(-.04,.01,a)*(1.-smoothstep(1.10,1.15,a))*(1.-smoothstep(.16,4.9,age));
}
void fragment() {
	ALBEDO=vec3(.115,.185,.215);
	METALLIC=.16;
	ROUGHNESS=.108;
	ALPHA=.14;
	vec3 rel=point-vec3(.132,hinge.y,hinge.z);
	float h=rel.y/cos(slope);
	float plane=dot(rel.yz,vec2(-sin(slope),cos(slope)));
	float residue=clamp(.42*deposits.x+.58*deposits.y,0.,1.);
	if(max(wet,max(residue,frost))>.001 && h>-.015 && h<.92 && abs(plane)<.19 && abs(point.x)<.87) {
		vec2 uv=vec2(rel.x,h);
		float clean=max(swept(uv+vec2(hinge.x,0)),swept(uv-vec2(hinge.x,0)));
		vec2 q=uv*53.;
		vec2 cell=floor(q);
		float rnd=fract(52.982*fract(dot(cell,vec2(.06711,.00584))));
		vec2 v=(fract(q)-.24-.52*fract(vec2(3.11,7.87)*rnd))*vec2(1.,.67);
		float beads=(1.-smoothstep(.048,.184,length(v)))*smoothstep(.13,.86,rnd);
		float film=(1.-clean)*wet;
		ALPHA+=film*(.026+beads*.27);
		ROUGHNESS=mix(.108,.053,film);
		NORMAL=normalize(NORMAL+vec3(v*beads*film*1.5,0.));
		// Mineral deposits follow the scuttle and outboard seal. The
		// inner sight line stays clear even with a fully salted body.
		float edge=max(1.-smoothstep(.01,.098,h),smoothstep(.65,.827,abs(point.x)));
		float crust=edge*(1.-clean)*(.55+.45*rnd);
		float crystals=crust*frost;
		float salt=crust*residue;
		ALBEDO=mix(ALBEDO,vec3(.38,.32,.23),salt*.52);
		ALBEDO=mix(ALBEDO,vec3(.58,.69,.72),crystals*.72);
		ROUGHNESS=mix(ROUGHNESS,.61,max(crystals,salt));
		ALPHA+=min(.19,.14*salt+.18*crystals);
	}
}
