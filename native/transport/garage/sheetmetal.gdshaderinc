// Authored GLB coordinates are metres in a common chassis frame: doors, carry
// gates and split luggage lids keep their source vertices as they articulate.
uniform vec4 enamel : source_color = vec4(0.32, 0.44, 0.45, 1.0);
// Optional per-model tint survives fuel/service and dirt updates.
uniform vec4 custom_enamel : source_color = vec4(0.);
uniform int finish_type = 0;
uniform vec4 road_dust : source_color = vec4(0.36, 0.32, 0.27, 1.0);
uniform vec4 road_salt : source_color = vec4(0.68, 0.65, 0.59, 1.0);
uniform vec2 axles = vec2(-1.475, 1.227);
uniform vec2 residue = vec2(0.0); // dirt, salt
uniform float rain = 0.0;
varying vec3 shell_pos;

float cell(vec2 q) {
	vec3 p = fract(vec3(q.xyx) * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float field(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f*f*(3.0-2.0*f);
	return mix(mix(cell(i),cell(i+vec2(1,0)),f.x),
		mix(cell(i+vec2(0,1)),cell(i+vec2(1,1)),f.x),f.y);
}

void vertex() {
	shell_pos = VERTEX;
}

void fragment() {
	vec3 p = shell_pos;
	// Derivatives must be evaluated outside the non-uniform height mask.
	vec2 d = fwidth(vec2(p.z + 0.74*p.x, p.y));
	float mud = 0.0;
	float brine = 0.0;
	if (max(residue.x,residue.y)>0.001 && p.y < 1.30) {
		// The plume climbs immediately behind the two actual wheel centres;
		// both ends and the bonnet use the same continuous body-space field.
		float tail = min(abs(p.z-axles.x-0.22), abs(p.z-axles.y-0.22));
		float wheel = (1.0-smoothstep(0.10,0.78,tail))*smoothstep(0.36,0.76,abs(p.x));
		vec2 yz = vec2(p.z + 0.74*p.x, p.y);
		float swath = field(yz*vec2(3.2,7.0));
		float trail = field(yz*vec2(17.0,10.0)+swath*0.43);
		// Small droplets on the dry tide line. Blend them away when the
		// footprint exceeds a few millimetres to keep distant paint quiet.
		float near_grain = 1.0-smoothstep(0.006,0.023,max(d.x,d.y));
		float mineral = 0.5;
		if (near_grain>0.001) {
			mineral = mix(0.5,field(yz*vec2(98.0,130.0)+trail*0.45),near_grain);
		}
		float line = 0.60+0.22*wheel+0.15*(swath-0.5)+0.055*(trail-0.5);
		float low = 1.0-smoothstep(line-0.20,line+0.18,p.y);
		float tide = 1.0-smoothstep(0.020,0.12,abs(p.y-line));
		mud = residue.x*low*(0.31+0.40*swath+0.13*trail);
		brine = residue.y*min(0.86, low*(0.14+0.34*trail)+0.40*tide*(0.30+0.70*swath)+low*(0.16*smoothstep(0.40,0.83,mineral)-0.045));
	}
	float film = clamp(mud+brine,0.0,1.0);
	vec3 basecoat=mix(enamel.rgb,custom_enamel.rgb,custom_enamel.a);
	ALBEDO = mix(mix(basecoat,road_dust.rgb,mud),road_salt.rgb,brine*(1.0-0.25*rain));
	ROUGHNESS = mix(mix(0.245,0.193,rain),mix(0.78,0.50,rain),film);
	METALLIC = mix(0.32,0.015,film);
	SPECULAR = 0.36;
	CLEARCOAT = mix(0.12,0.012,film);
	CLEARCOAT_ROUGHNESS = mix(mix(0.19,0.116,rain),0.54,film);
	if(finish_type==1){
		ROUGHNESS+=.19*(1.-film)*(1.-.65*rain);
		CLEARCOAT*=.42;
	}else if(finish_type==2){
		METALLIC+=.28*(1.-film);
		CLEARCOAT+=.12*(1.-film);
	}
}
