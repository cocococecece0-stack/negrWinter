shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;
uniform bool terrain=false;
uniform float inner;
uniform vec2 chart;
varying vec3 base;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float span=length(MODEL_MATRIX[3].xz-CAMERA_POSITION_WORLD.xz);
	if(!terrain && span<inner){
		POSITION=vec4(-2.,-2.,-2.,1.);
	}else{
		POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	}
	base=terrain ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
}
void fragment(){
	if(terrain && length(VERTEX)<inner)discard;
	ALBEDO=base;
	ROUGHNESS=.85;
}
