if(rv_debug!=0) {
	vec3 rv_out=ALBEDO;
	if(rv_debug==2) rv_out=rv_n*.5+.5;
	if(rv_debug==3) rv_out=vec3(ROUGHNESS);
	if(rv_debug==4) rv_out=vec3(AO,ROUGHNESS,METALLIC);
	if(rv_debug==5) rv_out=EMISSION;
	if(rv_debug==6) rv_out=ALBEDO/max(.0001,max(ALBEDO.r,max(ALBEDO.g,ALBEDO.b)));
	if(rv_debug==7) rv_out=mix(vec3(.23,.09,.015),vec3(.0,.67,.96),WorldWetness);
	if(rv_debug==8) {
		float l=dot(ALBEDO+EMISSION,vec3(.2126,.7152,.0722))*rv_exposure;
		rv_out=mix(vec3(.025,.071,.33),vec3(.11,.59,.26),smoothstep(.02,.18,l));
		rv_out=mix(rv_out,vec3(1.,.17,.02),smoothstep(.4,1.15,l));
	}
	ALBEDO=vec3(0.);
	SPECULAR=0.;
	METALLIC=0.;
	EMISSION=rv_out;
}
