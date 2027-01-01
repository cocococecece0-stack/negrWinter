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
	// Behind the first fold a higher, displaced curtain opens in gaps.
	// The violet hem is narrow, with softer oxygen light above it.
	float weave=u*.91-v*.37+.088*sin(6.*v+1.74*t);
	float pleat=sin(11.*weave-t+1.13*sin(6.3*v-t*.8));
	float hem=ray.y-(.415+.165*cos(4.6*weave+.71*t)+.044*pleat);
	float shaft=smoothstep(-.015,.026,hem)*exp(-7.*max(hem,.0));
	float fringe=exp(-abs(hem+.007)*72.);
	float rays=.59+.29*sin(83.*weave+.64*t+pleat)+.12*cos(153.*weave-1.2*t);
	float fold=(.55+.45*pleat)*(.78-.47*seam)*rays;
	vec3 back=fold*(vec3(.079,.479,.408)*shaft+vec3(.298,.078,.221)*fringe);
	return weight*fade*(back+vec3(.059,.427,.261)*seam*filaments+vec3(.108,.128,.268)*veil*(.35+.45*filaments));
}
