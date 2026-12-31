shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = COLOR.a;
	METALLIC = smoothstep(.18,.26,COLOR.a)*(1.-smoothstep(.34,.55,COLOR.a))*.78;
	SPECULAR = mix(.42,.25,COLOR.a);
}
