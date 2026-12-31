shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;
uniform float inner;
uniform bool roadbed = false;
varying vec3 base;
varying float span;
void vertex(){
	// The active chart is local to the camera. Its horizon culls whole
	// 100 m cells. Every projecting bay, drum, cornice and stack must
	// cross that very same boundary with the wall that supports it.
	vec2 centre=round(MODEL_MATRIX[3].xz*.01)*100.;
	bool owned=inner>0. && length(centre-CAMERA_POSITION_WORLD.xz)<=inner;
	POSITION=owned ? vec4(-2.,-2.,-2.,1.) : PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	span=length((MODEL_MATRIX*vec4(VERTEX,1.)).xz-CAMERA_POSITION_WORLD.xz);
	base=pow(COLOR.rgb,vec3(2.2));
}
void fragment(){
	if (roadbed && span<920.) discard;
	ALBEDO=base;
	ROUGHNESS=.85;
}
