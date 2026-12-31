// Direction-space curtains share the same sky/reflection function. The
// transverse coordinate folds around a pole without a longitude seam.
vec3 polar_light(vec3 ray,float seconds,float weight){
	if(weight<.001 || ray.y<.025) return vec3(0.);
	vec2 pole=ray.xz;
	float u=dot(pole,vec2(.87,.49)), v=dot(pole,vec2(-.49,.87));
	float t=seconds*.044;
	float bend=.29+.13*sin(u*4.6+v*2.9+t)+.038*cos(u*12.9-v*3.1-t*.61);
	float h=ray.y-bend;
	float filaments=.56+.25*sin(48.*u+8.*v+ray.y*2.1+sin(u*6.+t))+.13*cos(92.*u-11.*v+t*.4);
	float fade=smoothstep(.022,.16,ray.y)*(.61+.39*smoothstep(-.9,.7,v));
	float seam=smoothstep(-.026,.014,h)*exp(-max(h,0.)*(9.+2.*v));
	float veil=smoothstep(-.02,.045,h-.11)*exp(-max(h-.11,0.)*12.);
	return weight*fade*(vec3(.059,.427,.261)*seam*filaments+vec3(.108,.128,.268)*veil*(.35+.45*filaments));
}
