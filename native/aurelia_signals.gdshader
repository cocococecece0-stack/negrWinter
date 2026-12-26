shader_type spatial;
render_mode unshaded;
uniform vec4 signals = vec4(0.,2.,1.,0.);
varying flat vec3 bulb;
void vertex(){
	bool vertical = INSTANCE_CUSTOM.r < .5;
	float phase = vertical ? signals.x : signals.y;
	float walk = vertical ? signals.z : signals.w;
	float lens = round(INSTANCE_CUSTOM.g*3.);
	bool lit = abs(phase-lens)<.5;
	vec3 color = lens<.5 ? vec3(.05,1.,.44) : (lens<1.5 ? vec3(1.,.48,.035) : vec3(1.,.035,.012));
	if(lens>2.5){
		color = walk>.5 ? vec3(.35,1.,.72) : vec3(1.,.08,.03);
		lit = true;
	}
	bulb = color*(lit ? 1.6 : .045);
}
void fragment(){
	ALBEDO = bulb;
}
