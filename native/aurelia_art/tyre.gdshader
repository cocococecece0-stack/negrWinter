shader_type spatial;
varying vec3 p;
instance uniform float steer = 0.;
void vertex(){
	p=VERTEX;
	if (steer>.0001) {
		// Undo the axle spin around X after yaw in car space. Each wheel
		// turns about its own hub with a tighter angle on the inside.
		float side = sign(VERTEX.x);
		// 2.63 m wheelbase, 1.66 m track, 3.1 m centre radius.
		float a = steer*(side<0. ? .8587 : .5898);
		float c = MODEL_MATRIX[1].y;
		float s = -MODEL_MATRIX[2].y;
		mat2 spin = mat2(vec2(c,s),vec2(-s,c));
		mat2 turn = mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)));
		VERTEX.x -= side*.83;
		VERTEX.yz = spin*VERTEX.yz;
		NORMAL.yz = spin*NORMAL.yz;
		VERTEX.xz = turn*VERTEX.xz;
		NORMAL.xz = turn*NORMAL.xz;
		VERTEX.yz = transpose(spin)*VERTEX.yz;
		NORMAL.yz = transpose(spin)*NORMAL.yz;
		VERTEX.x += side*.83;
	}
}
void fragment(){
	float rubber = 1.-step(.23,UV.x);
	float radius = length(p.yz);
	float wall = smoothstep(.31,.34,radius)*(1.-smoothstep(.37,.417,radius));
	float rib = smoothstep(.09,.39,abs(fract(radius*73.)-.5));
	vec3 alloy = mix(vec3(.246,.282,.31),vec3(.041,.043,.049),step(.7,UV.x));
	ALBEDO = mix(alloy,vec3(.011,.012,.013)+.014*wall*rib,rubber);
	METALLIC = .837*(1.-rubber);
	ROUGHNESS = mix(.29,.835,rubber);
	AO = mix(.39,1.,smoothstep(.0,.31,(INV_VIEW_MATRIX*vec4(VERTEX,1.)).y+.085));
}
