shader_type spatial;
uniform sampler2D enamel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint : source_color;
uniform bool coach;
uniform float roll;
uniform float braking;
uniform float rain;
uniform int line_id;
varying vec3 point;
varying flat float finish;

void vertex() {
	point = VERTEX;
	finish = floor(UV2.x);
	if (fract(UV2.x)>.5) {
		vec2 hub = coach ? vec2(.438,sign(VERTEX.z)*1.945) :
			vec2(.32,VERTEX.z>0. ? 1.298 : -1.316);
		mat2 turn = mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)));
		VERTEX.yz = hub+turn*(VERTEX.yz-hub);
		NORMAL.yz = turn*NORMAL.yz;
		TANGENT.yz = turn*TANGENT.yz;
		BINORMAL.yz = turn*BINORMAL.yz;
	}
}

// Two LED digits in the existing destination box above the windshield.
float digit(vec2 p, int n) {
	const int segments[10] = int[10](63,6,91,79,102,109,125,7,127,111);
	int k = abs(p.y)>.8 ? (p.y>0. ? 0 : 3) : (abs(p.y)<.10 ? 6 :
		(p.x>0. ? (p.y>0. ? 1 : 2) : (p.y>0. ? 5 : 4)));
	float side = step(.31,abs(p.x))*step(abs(p.x),.48);
	float bar = step(abs(p.x),.42)*step(abs(abs(p.y)-.86),.09);
	return max(side*step(abs(p.y),.87),max(bar,step(abs(p.y),.09)*step(abs(p.x),.42))) *
		float((segments[n] & (1<<k))!=0);
}

void fragment() {
	vec2 uv = UV*.83;
	vec3 arm = texture(orm,uv).rgb;
	vec3 base = finish==11. ? paint : COLOR.rgb;
	bool window = finish==6.;
	bool metal = finish==1. || finish==2.;
	bool coat = finish==0. || finish==11.;
	float wear = coat ? .22*(1.-smoothstep(.34,1.,point.y))*arm.g : 0.;
	ALBEDO = mix(base,vec3(.108,.107,.094),wear);
	ROUGHNESS = window ? .094 : (metal ? .34 : (finish==7. ? .85 : .76));
	METALLIC = window ? .29 : (metal ? .77 : .0);
	if (coat || metal) {
		ALBEDO *= .86+.33*texture(enamel,uv).rgb;
		NORMAL_MAP = texture(normal_gl,uv).rgb;
		NORMAL_MAP_DEPTH = .36;
		if (coat) ROUGHNESS = .19+.12*arm.g+.46*wear-.04*rain;
	}
	AO = UV2.y*(coat || metal ? arm.r : 1.);
	float end = coach ? 3.56 : 2.15;
	if (point.z>end && base.r>.35 && base.g>.33 && point.y<1.) {
		EMISSION = vec3(.96,.88,.69)*1.7;
	} else if (point.z< -end+.09 && base.r>.17 && base.g<.09 && point.y<1.1) {
		EMISSION = vec3(.8,.035,.013)*(.6+braking*2.);
	}
	if (coach && point.z>3.46 && abs(point.y-2.638)<.083 && abs(point.x)<.15) {
		vec2 p = vec2(point.x,point.y-2.638)*13.;
		EMISSION += vec3(1.,.56,.12)*digit(vec2(p.x-sign(p.x)*.6,p.y),p.x<0. ? 1 : line_id)*2.;
	}
}
