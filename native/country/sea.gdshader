shader_type spatial;
// Elevations packed once from the same survey used to build the bank mesh.
// No scene-colour/depth fetch, viewport, probe or renderer-specific SSR.
uniform sampler2D bed : filter_linear, repeat_disable;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rain;
varying vec2 q;
void vertex(){
	q=VERTEX.xz;
}
void fragment(){
	vec2 t=(q/5.+1200.5)/2401.;
	float depth=max(0.,texture(bed,t).r*21.25-2.32);
	vec2 a=texture(relief,q*.094+vec2(TIME*.012,0.)).rg-.5;
	vec2 b=texture(relief,vec2(-q.y,q.x)*.21-vec2(0.,TIME*.032)).rg-.5;
	vec2 current=vec2(.93,.37);
	float swell=dot(current,q)*.95-TIME*1.43;
	float shoal=1.-smoothstep(.3,6.4,depth);
	float cap=sin(swell+2.2*b.g)+.62*sin(dot(q,vec2(-.54,1.87))+TIME*1.23);
	vec2 n=(a+vec2(b.y,-b.x))*(.29+.15*rain)+.022*cap*current;
	float wash=1.-smoothstep(.03,.43,depth+.1*sin(swell)+a.x*.48);
	float foam=wash*smoothstep(-.31,.48,b.g+cap*.27+.14);
	float grazing=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	vec3 water=mix(vec3(.011,.055,.075),vec3(.085,.144,.112),shoal);
	water=mix(water,vec3(.14,.23,.26),grazing*.72);
	ALBEDO=mix(water,vec3(.58,.65,.62),foam*.75);
	ROUGHNESS=clamp(.155+.086*rain+.055*shoal+foam*.42,.15,.8);
	NORMAL_MAP=vec3(n+.5,1.);
	NORMAL_MAP_DEPTH=1.-.8*smoothstep(124.,620.,length(VERTEX));
}
