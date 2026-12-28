shader_type spatial;
uniform vec3 enamel : source_color;
uniform float number;
uniform float rain;
uniform sampler2D stamp : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D deposits : filter_linear_mipmap, repeat_enable;
varying vec3 p;
varying flat float kind;
void vertex(){
	kind = UV2.x;
	p = VERTEX;
}
void fragment(){
	float side = smoothstep(.66,.89,abs(p.x));
	float grit = texture(deposits,vec2(p.z+.35*p.x,p.y-.07*p.z)*vec2(1.04,.689)).r;
	float arch = length(vec2(p.y-.441,min(abs(p.z+1.35),abs(p.z-1.28))));
	float spray = (1.-smoothstep(.49,.68,arch))*side;
	float dirty = (1.-smoothstep(.16,.79,p.y))*(.42+.77*grit)+.34*spray;
	vec3 base = enamel;
	float metal = .43;
	float rough = .19;
	float clear = .86;
	if(kind<.5) {
		float panel = min(abs(p.z+.851),abs(p.z-.66));
		float line = 1.-smoothstep(.003,.012+min(.027,fwidth(p.z)),panel);
		float seal = 1.-smoothstep(.005,.019,abs(p.y-.322));
		base *= 1.-side*.69*max(line,seal);
		base *= 1.-.63*spray*(1.-smoothstep(.44,.481,arch));
		base = mix(base,vec3(.108,.093,.079),.47*dirty);
		clear *= 1.-.63*dirty;
		rough = .216-.055*rain+.283*dirty;
	} else if(kind<1.5) {
		float gasket = 1.-smoothstep(.014,.065,abs(p.y-.99-.032*p.z));
		float heater = abs(fract(p.z*22.)-.5);
		float filament = (1.-smoothstep(.0,.052,heater))*smoothstep(.78,.86,p.z)*(1.-smoothstep(.01,.077,fwidth(p.z)));
		base = mix(vec3(.009,.026,.041),vec3(.105,.076,.054),filament);
		base *= 1.-.72*gasket;
		rough = .077+.064*grit+.123*gasket;
		metal = .32;
		clear = .44;
	} else if(kind<2.5) {
		base = vec3(.243,.29,.31);
		metal = .81;
		rough = .292;
	} else if(kind<3.5) {
		vec2 at = vec2(UV.x,(9.+90.*UV.y+100.*number)/512.);
		base = texture(stamp,at).rgb*vec3(.75,.728,.65);
		clear = .11;
		rough = .396;
	} else {
		base = vec3(.014,.017,.018);
		clear = 0.;
		metal = 0.;
		rough = .687;
	}
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	CLEARCOAT = clear;
	CLEARCOAT_ROUGHNESS = .13+.124*grit;
	AO = smoothstep(.0,.33,p.y);
}
