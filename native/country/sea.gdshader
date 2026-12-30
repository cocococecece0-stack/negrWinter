shader_type spatial;
// Elevations packed once from the same survey used to build the bank mesh.
// No scene-colour/depth fetch, viewport, probe or renderer-specific SSR.
uniform sampler2D bed : filter_linear, repeat_disable;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rain;
varying vec2 q;
void vertex(){
	q=VERTEX.xz;
	NORMAL=vec3(0.,1.,0.);
	TANGENT=vec3(1.,0.,0.);
	BINORMAL=vec3(0.,0.,1.);
}
void fragment(){
	vec2 t=(q/5.+1200.5)/2401.;
	float depth=max(0.,texture(bed,t).r*21.25-2.32);
	// Two oblique wave trains. A long-period fetch field modulates
	// their local direction and breaks up the specular comb at distance.
	vec2 fetch=texture(relief,q*.00812-vec2(TIME*.0024,0.)).rg-.5;
	vec2 inlet=vec2(texture(bed,t+vec2(.00041649,0.)).r-texture(bed,t-vec2(.00041649,0.)).r,
	                texture(bed,t+vec2(0.,.00041649)).r-texture(bed,t-vec2(0.,.00041649)).r);
	vec2 bend=q+fetch*1.7;
	vec2 a=texture(relief,bend*.094+vec2(TIME*.012,0.)).rg-.5;
	vec2 b=texture(relief,mat2(vec2(.6,.8),vec2(-.8,.6))*bend*.21-vec2(0.,TIME*.032)).rg-.5;
	vec2 current=vec2(.93,.37);
	float swell=dot(current,bend)*.95-TIME*1.43;
	float shoal=1.-smoothstep(.3,6.4,depth);
	float cap=sin(swell+2.2*b.g)+.62*sin(dot(q,vec2(-.54,1.87))+TIME*1.23);
	vec2 side=vec2(.6*b.x+.8*b.y,-.8*b.x+.6*b.y);
	vec2 n=(a+side)*(.29+.15*rain)+fetch*.053+.014*cap*current*(1.-smoothstep(21.,96.,length(VERTEX)));
	// Short broken fronts follow the actual shoal and the local bed gradient.
	float phase=depth*7.7-TIME*1.34+1.8*fetch.x+1.72*b.x;
	float crest=smoothstep(.36,.97,cos(phase));
	float wash=1.-smoothstep(.12,1.36,depth+a.x*.48);
	float foam=wash*clamp(.25+2.2*length(inlet),.2,1.)*(.28+.72*crest)*smoothstep(-.3,.29,b.g+a.r+.16);
	n+=inlet*foam*.39;
	float grazing=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	vec3 water=mix(vec3(.011,.055,.075),vec3(.085,.144,.112),shoal);
	water=mix(water,vec3(.155,.23,.255),grazing*.67);
	ALBEDO=mix(water,vec3(.58,.65,.62),foam*.75);
	ROUGHNESS=clamp(.155+.086*rain+.055*shoal+foam*.42,.15,.8);
	NORMAL_MAP=vec3(n+.5,1.);
	NORMAL_MAP_DEPTH=1.-.8*smoothstep(124.,620.,length(VERTEX));
}
