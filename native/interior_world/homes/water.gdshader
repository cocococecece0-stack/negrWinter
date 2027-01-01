shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// One surface per running fixture. Region 0 = stream, 1 = curved wet ceramic,
// 2 = floor, 3 = thin puddle around the drain. Local metres, no screen copy.
uniform float film=0.;
uniform float flow=0.;
uniform vec3 strike=vec3(6.18,.994,3.007);
varying vec3 local;
varying flat float zone;
void vertex(){
	zone=UV.x;
	local=VERTEX-strike;
	if (zone<.5) {
		float slide=local.y*56.+TIME*21.+local.x*86.;
		VERTEX.x+=.0008*sin(slide);
		VERTEX.z+=.00065*cos(slide*1.31);
	}
}
void fragment(){
	float rim=1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.);
	float r=length(local.xz);
	float bead=sin(local.y*105.+TIME*30.+local.x*117.);
	float wave=sin(r*280.-TIME*18.)*(1.-smoothstep(.016,.123,r))*flow;
	float stream=1.-step(.5,zone);
	float amount=mix(film,flow,stream);
	if (zone>1.5 && zone<2.5) {
		amount*=1.-smoothstep(.18,.56,r+.047*sin(local.x*31.)*cos(local.z*21.));
	}
	float sheen=rim*rim;
	ALBEDO=vec3(.14,.26,.29)+vec3(.26,.31,.32)*(sheen+.26*bead*stream+.44*wave);
	ROUGHNESS=mix(.24,.068,amount);
	SPECULAR=.64;
	EMISSION=vec3(.15,.21,.22)*(.28+sheen+.18*bead)*stream;
	ALPHA=amount*clamp(.17+sheen*.46+stream*(.29+.17*bead)+.18*wave,.04,.84);
}
