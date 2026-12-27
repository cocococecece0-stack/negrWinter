shader_type spatial;
render_mode unshaded;
uniform bool night = false;
varying vec2 bays;
varying flat float side;
void vertex(){
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	bays = vec2((abs(NORMAL.x)>.5 ? p.z : p.x)*.55,p.y/3.15);
	side = dot(NORMAL,vec3(.11,.24,-.13));
}
void fragment(){
	vec3 wall = COLOR.rgb*(.43+side);
	if (!night) {
		ALBEDO = wall;
	} else {
		float zone = fract(dot(floor(bays),vec2(.314,.638)));
		float filter_width = max(fwidth(bays.x),fwidth(bays.y));
		float glow = (1.-smoothstep(.33,1.2,filter_width))*smoothstep(.74,.97,zone);
		ALBEDO = wall*.065+vec3(.54,.31,.14)*glow;
	}
}
