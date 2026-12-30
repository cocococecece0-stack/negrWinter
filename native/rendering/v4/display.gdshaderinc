if(rv_debug!=0) {
	vec3 rv_out=ALBEDO;
	if(rv_debug==2) rv_out=rv_n*.5+.5;
	if(rv_debug==3) rv_out=vec3(ROUGHNESS);
	if(rv_debug==4) rv_out=vec3(AO,ROUGHNESS,METALLIC);
	if(rv_debug==5) rv_out=EMISSION;
	ALBEDO=vec3(0.);
	SPECULAR=0.;
	METALLIC=0.;
	EMISSION=rv_out;
}
