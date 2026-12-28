shader_type spatial;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
	float rubber = 1.-step(.23,UV.x);
	float radius = length(p.yz);
	float wall = smoothstep(.31,.34,radius)*(1.-smoothstep(.37,.417,radius));
	float rib = smoothstep(.09,.39,abs(fract(radius*73.)-.5));
	vec3 alloy = mix(vec3(.246,.282,.31),vec3(.041,.043,.049),step(.7,UV.x));
	ALBEDO = mix(alloy,vec3(.011,.012,.013)+.014*wall*rib,rubber);
	METALLIC = .837*(1.-rubber);
	ROUGHNESS = mix(.29,.835,rubber);
	AO = mix(.39,1.,smoothstep(.0,.31,(INV_VIEW_MATRIX*vec4(VERTEX,1.)).y+.085));
}
