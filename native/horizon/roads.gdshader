shader_type spatial;
render_mode shadows_disabled, specular_disabled;
global uniform vec4 world_film;
uniform sampler2D paving : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform int region;
uniform float inner = 0.;
varying vec2 offset;
varying vec2 world;
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	offset = world-MODEL_MATRIX[3].xz;
	bool owned=inner>0. && length(MODEL_MATRIX[3].xz-CAMERA_POSITION_WORLD.xz)<=inner;
	POSITION=owned ? vec4(-2.,-2.,-2.,1.) : PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
}
void fragment(){
	vec2 span = max(vec2(.15), fwidth(offset));
	vec2 axis = abs(offset);
	vec2 mask = 1.-smoothstep(7.-span,7.+span,axis);
	float road = max(mask.x,mask.y);
	vec3 sample_col = texture(paving,world/3.).rgb;
	vec3 kerb = region==0 ? vec3(.52,.594,.64) : vec3(.23,.245,.25);
	vec3 base = region==0 ? vec3(.1,.128,.147) : vec3(.047,.052,.06);
	float tracks = smoothstep(.5,2.,min(axis.x,axis.y));
	if(region==0) base += vec3(.065,.068,.068)*tracks;
	if(region==9) road = 0.;
	ALBEDO = mix(kerb,base,road)*(.83+min(.46,sample_col.g*1.6));
	ROUGHNESS = mix(.91,mix(.69,.46,world_film.y),road);
}
