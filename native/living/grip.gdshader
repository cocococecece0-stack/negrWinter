shader_type spatial;
uniform sampler2D weave : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fibres : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float grip = .28;
uniform float index_grip = .28;
uniform float side = 1.;
varying float seam;
void vertex(){
	// Rotate from fingertip to palm in the original bind space. UV2 carries
	// the MakeHuman thumb weights. The thumb opposes the other fingers.
	float thumb = 1.-UV2.x;
	float flex = mix(grip,index_grip,UV2.y);
	float reach = -VERTEX.z;
	float extra = side*VERTEX.x;
	seam = smoothstep(.123,.139,reach)*(1.-smoothstep(.155,.166,reach));
	for(int j=0;j<3;j++) {
		float hinge = (.202-.034*float(j))-.24*max(extra,0.);
		float angle = -flex*(.66+.15*float(j))*smoothstep(hinge-.009,hinge+.009,reach)*thumb;
		mat2 curl = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
		VERTEX.yz = curl*(VERTEX.yz+vec2(.004,hinge))-vec2(.004,hinge);
		NORMAL.yz = curl*NORMAL.yz;
		TANGENT.yz = curl*TANGENT.yz;
		BINORMAL.yz = curl*BINORMAL.yz;
	}
	float oppose = side*UV2.x*(grip*.79+.17*max(0.,grip-index_grip));
	mat2 turn = mat2(vec2(cos(oppose),sin(oppose)),vec2(-sin(oppose),cos(oppose)));
	VERTEX.xy = turn*VERTEX.xy;
	NORMAL.xy = turn*NORMAL.xy;
	TANGENT.xy = turn*TANGENT.xy;
	BINORMAL.xy = turn*BINORMAL.xy;
}
void fragment(){
	vec2 st = UV*17.;
	vec3 map = texture(orm,st).rgb;
	ALBEDO = mix(vec3(.032,.044,.055),vec3(.013,.017,.02),seam)*(.66+texture(weave,st).g*2.5);
	AO = map.r;
	ROUGHNESS = .28+.52*map.g-.13*seam;
	NORMAL_MAP = texture(fibres,st).rgb;
	NORMAL_MAP_DEPTH = 1.;
}
