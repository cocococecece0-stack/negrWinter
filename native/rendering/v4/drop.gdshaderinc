// Local optical approximation. The opaque depth test rejects covered drops.
// Refract an analytic ground/sky pair, so there is no screen copy or halo
// leaking across a foreground edge on Mobile or Compatibility.
vec4 lens_sample(vec2 xy, vec3 incident){
	float r2=dot(xy,xy);
	float h=sqrt(max(0.,1.-r2));
	vec3 n=vec3(xy,h);
	vec3 bent=refract(vec3(0.,0.,-1.),n,.753);
	float line=smoothstep(-.23,.12,bent.y);
	vec3 through=mix(vec3(.08,.115,.139),incident*.76,line);
	float face=1.-h;
	float fresnel=.024+.41*face*face*face;
	vec2 source=xy+vec2(.29,.46);
	float glint=exp(-40.*dot(source,source));
	vec2 caustic=xy-vec2(.15,.46);
	float glow=exp(-7.*caustic.x*caustic.x-35.*caustic.y*caustic.y);
	vec3 out_color=mix(through,incident,fresnel)+vec3(1.4,1.35,1.27)*glint+incident*glow*.64;
	float cover=1.-smoothstep(.71,1.,r2);
	return vec4(out_color,cover*(.12+.16*line+.72*glint+.32*glow));
}
