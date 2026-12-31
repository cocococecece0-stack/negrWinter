shader_type spatial;
render_mode unshaded, fog_disabled;
varying vec3 needle;
void vertex(){
	vec3 n=normalize(NORMAL);
	float light=max(0.,dot(n,normalize(vec3(-.6,.68,-.43))));
	vec3 tone=pow(COLOR.rgb,vec3(2.2));
	needle=tone*(.56+.86*light)+vec3(.009,.012,.014);
}
void fragment(){
	ALBEDO=OUTPUT_IS_SRGB?pow(needle,vec3(1./2.2)):needle;
}
