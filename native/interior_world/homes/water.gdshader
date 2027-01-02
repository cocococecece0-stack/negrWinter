shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// One surface per running fixture. Region 0 = stream, 1 = curved wet ceramic,
// 2 = floor, 3 = thin puddle around the drain. Local metres, no screen copy.
uniform float film=0.;
uniform float flow=0.;
uniform bool basin=false;
uniform vec3 strike=vec3(6.18,.985,2.952);
varying vec3 local;
varying flat float zone;
void vertex(){
	zone=UV.x;
	local=VERTEX-strike;
	if (zone<.5) {
		// The existing 179 mm mixer spout and impact remain fixed. Narrow
		// the core toward the drain and fade displacement at both ends.
		if(basin){
			float height=clamp(local.y/.179,0.,1.);
			float radius=(.48+.52*flow)*(.79+.21*height);
			VERTEX.xz=strike.xz+local.xz*radius;
		}
		float slide=local.y*56.+TIME*21.+local.x*86.;
		float bend=basin?smoothstep(0.,.05,min(local.y,.179-local.y)):1.;
		VERTEX.x+=bend*.0008*sin(slide);
		VERTEX.z+=bend*.00065*cos(slide*1.31);
	} else if(basin && zone>2.5) {
		// A low annular splash, no particles or extra surface pass.
		float lobe=sin(local.x*317.+TIME*10.)*cos(local.z*341.-TIME*13.);
		VERTEX.y+=.004*lobe*flow*(1.-smoothstep(.016,.041,length(local.xz)));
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
	if(basin) {
		// The porcelain stays wet after the handle closes. The bright
		// contact ring and the refracting ridge stop with the stream.
		float ridge=pow(max(0.,dot(NORMAL,normalize(vec3(.47,.06,.88)))),12.);
		float fall=local.y*(73.-112.*local.y)+TIME*13.;
		ridge*=.84+.16*sin(fall);
		if(stream>.5){
			NORMAL=normalize(NORMAL+vec3(.074*cos(fall),.05*bead,.035*sin(fall)));
		}
		float strike_ring=1.-smoothstep(.004,.021,abs(r-.025));
		sheen+=flow*(.44*stream*ridge+.34*strike_ring*(1.-stream));
		if(zone>.5 && zone<1.5) {
			float ripple=sin(217.*r-16.*TIME)*flow*(1.-smoothstep(.036,.153,r));
			NORMAL=normalize(NORMAL+vec3(ripple*.146,ripple*.062,0.));
			amount*=1.-smoothstep(.105,.23,r+.013*sin(49.*local.x));
		}
	}
	ALBEDO=vec3(.14,.26,.29)+vec3(.26,.31,.32)*(sheen+.26*bead*stream+.44*wave);
	ROUGHNESS=mix(.24,.068,amount);
	SPECULAR=.64;
	EMISSION=vec3(.15,.21,.22)*(.28+sheen+.18*bead)*stream;
	if(basin && stream>.5){
		// A narrow clear centre carries the highlight. Avoid an opaque
		// emissive rod in the dark when the circuit is off.
		EMISSION+=vec3(.075,.118,.142)*(.61+.18*bead+sheen);
		ALBEDO=mix(ALBEDO,vec3(.47,.54,.53),.25);
	}
	ALPHA=amount*clamp(.17+sheen*.46+stream*(.29+.17*bead)+.18*wave,.04,.84);
}
