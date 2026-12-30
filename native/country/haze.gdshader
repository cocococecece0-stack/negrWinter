shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;
uniform float inner;
varying vec3 base;
void vertex(){
	float span=length(MODEL_MATRIX[3].xz-CAMERA_POSITION_WORLD.xz);
	if(span<inner){
		POSITION=vec4(-2.,-2.,-2.,1.);
	}else{
		POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	}
	base=pow(COLOR.rgb,vec3(2.2));
}
void fragment(){
	ALBEDO=base;
	ROUGHNESS=.85;
}
