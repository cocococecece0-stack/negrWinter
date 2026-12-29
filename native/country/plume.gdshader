shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
varying float age;
void vertex(){
	age=INSTANCE_CUSTOM.y;
	float radius=length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX=mat4(vec4(radius,0.,0.,0.),vec4(0.,radius,0.,0.),vec4(0.,0.,radius,0.),VIEW_MATRIX*MODEL_MATRIX[3]);
}
void fragment(){
	ALBEDO=vec3(.29,.32,.32);
	ALPHA=.38*(1.-age)*(1.-smoothstep(.03,.5,length(UV-.5)));
}
