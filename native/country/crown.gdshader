shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D plate : source_color,filter_linear_mipmap_anisotropic;
uniform float load_snow = 0.;
varying float mirrored;
void vertex(){
	mirrored=INSTANCE_CUSTOM.x;
	float scale=length(MODEL_MATRIX[0].xyz);
	vec3 side=normalize(cross(vec3(0.,1.,0.),INV_VIEW_MATRIX[2].xyz));
	vec3 point=MODEL_MATRIX[3].xyz+(VERTEX.x*side+vec3(0.,VERTEX.y+5.24,0.))*scale;
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.);
	NORMAL=vec3(0.,1.,0.);
}
void fragment(){
	vec4 c=texture(plate,vec2(mix(UV.x,1.-UV.x,mirrored),UV.y));
	ALPHA=c.a;
	ALPHA_SCISSOR_THRESHOLD=.215;
	float snow=load_snow*smoothstep(.024,.15,c.g)*smoothstep(.12,.48,1.-UV.y);
	ALBEDO=mix(c.rgb*1.41,vec3(.51,.58,.64),snow*.71);
	ROUGHNESS=.84;
}
