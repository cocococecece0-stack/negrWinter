shader_type spatial;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float wet : hint_range(0.0,1.0) = .80;
varying vec3 world;
void vertex() { world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
float hash21(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void fragment() {
	vec2 p=world.xz;
	vec2 uv=p*.67;
	vec3 pigment=texture(rock,uv).rgb;
	vec3 normal=texture(relief,uv).rgb;
	vec3 arm=texture(grain,uv).rgb;
	float basin=texture(grain,p*.047+vec2(.26,.11)).g;
	float water=smoothstep(.17,.81,wet*.77+(1.-basin)*.4+(1.-arm.r)*.31-.28);
	vec2 ripples=vec2(0.);
	vec2 footprint=fwidth(p);
	float visible=1.-smoothstep(.013,.11,max(footprint.x,footprint.y));
	// Wavy water only where water can accumulate. Dissolve subpixel rings and
	// flatten the aggregate normal toward the level surface of deep puddles.
	if(water*visible>.022) {
		for(int i=0;i<2;i++) {
			vec2 grid=p*(1.46+float(i)*.36)+float(i)*8.67;
			vec2 id=floor(grid);
			float key=hash21(id);
			float age=fract(TIME*.81+key*8.);
			vec2 off=fract(grid)-.5+(vec2(key,hash21(id+17.))-.5)*.25;
			float r=length(off);
			float t=(r-age*.33);
			ripples+=off/max(r,.001)*sin(t*105.)*exp(-abs(t)*26.)*(1.-age)*.041;
		}
	}
	ALBEDO=pigment*mix(vec3(.95,.98,1.),vec3(.32,.37,.40),water);
	AO=mix(arm.r,1.,water*.38);
	ROUGHNESS=mix(clamp(arm.g,.47,.94),.077+arm.g*.067,water);
	SPECULAR=mix(.40,.54,water);
	METALLIC=0.;
	NORMAL_MAP=vec3(mix(normal.xy,vec2(.5),water*.91)+ripples*water*visible,normal.z);
	NORMAL_MAP_DEPTH=mix(.72,.41,water);
}
