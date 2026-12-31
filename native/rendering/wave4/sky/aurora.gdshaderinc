vec3 polar_light(vec3 ray,float seconds,float weight){
	if(weight<.001 || ray.y<.025) return vec3(0.);
	float x=ray.x+ray.z*.42;
	float arc=.39+.12*sin(4.*x+seconds*.064)+.049*sin(13.*x-seconds*.087);
	float y=ray.y-arc;
	float brush=.64+.26*sin(42.*x+3.*ray.y+seconds*.36)+.10*cos(141.*x+seconds*.65);
	float fold=exp(-abs(y)*10.)*smoothstep(-.049,.012,y)*brush;
	float echo=exp(-abs(y-.174)*24.)*(.12+.26*brush);
	return weight*(vec3(.068,.52,.337)*fold+vec3(.156,.234,.42)*echo)*smoothstep(.01,.16,ray.y);
}
