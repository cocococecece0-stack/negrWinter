shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weave : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fibres : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float snow_amount=0.3;
varying vec3 grain_position;
varying float seam;
void vertex(){
	// Original Courier glove uses UV2 thumb weights. Fit its four curled
	// fingers around the protective case without blocking the live display.
	float thumb=1.-UV2.x;
	float reach=-VERTEX.z;
	float extra=VERTEX.x;
	seam=smoothstep(.123,.139,reach)*(1.-smoothstep(.155,.166,reach));
	for(int j=0;j<3;j++){
		float hinge=(.202-.034*float(j))-.24*max(extra,0.);
		float angle=-.53*(.66+.15*float(j))*smoothstep(hinge-.009,hinge+.009,reach)*thumb;
		mat2 curl=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
		VERTEX.yz=curl*(VERTEX.yz+vec2(.004,hinge))-vec2(.004,hinge);
		NORMAL.yz=curl*NORMAL.yz;
		TANGENT.yz=curl*TANGENT.yz;
		BINORMAL.yz=curl*BINORMAL.yz;
	}
	float oppose=UV2.x*.39;
	mat2 turn=mat2(vec2(cos(oppose),sin(oppose)),vec2(-sin(oppose),cos(oppose)));
	VERTEX.xy=turn*VERTEX.xy;
	NORMAL.xy=turn*NORMAL.xy;
	TANGENT.xy=turn*TANGENT.xy;
	BINORMAL.xy=turn*BINORMAL.xy;
	// Opposing thumb shifts toward the case's right edge while the
	// fingers wrap the left, shortening the over-extended open-hand pose.
	VERTEX+=vec3(-.008,-.015,.048)*UV2.x;
	// Model-space palm arches to meet the handset back; the tips and
	// wrist stay in their authored positions. No visible screen intrusion.
	float arch=smoothstep(.045,.09,reach)*(1.-smoothstep(.135,.18,reach))*(1.-.82*UV2.x);
	VERTEX.y-=.045*arch;
	grain_position=VERTEX;
}
void fragment(){
	vec2 st=UV*17.;
	vec3 maps=texture(orm,st).rgb;
	float v=texture(weave,st).g;
	vec3 base=mix(vec3(.025,.032,.040),vec3(.012,.017,.022),seam)*(.72+v*1.38);
	// Snow dust occupies only a few small cells on the garment itself.
	vec3 cell=floor(grain_position*780.);
	float seed=fract(sin(dot(cell,vec3(19.27,41.53,99.19)))*43758.5453);
	float dot_shape=1.-smoothstep(.21,.40,length(fract(grain_position*780.)-.5));
	float speck=step(1.-.021*snow_amount,seed)*dot_shape;
	ALBEDO=mix(base,vec3(.75,.79,.83),speck);
	AO=maps.r;
	ROUGHNESS=mix(clamp(.71+.17*(maps.g-.5),.61,.88),.96,speck);
	SPECULAR=.23;
	METALLIC=0.;
	NORMAL_MAP=texture(fibres,st).rgb;
	NORMAL_MAP_DEPTH=1.05;
}
