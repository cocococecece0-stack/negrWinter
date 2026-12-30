shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D plate : source_color,filter_linear_mipmap_anisotropic;
uniform float load_snow = 0.;
uniform bool fir = true;
varying vec3 habitat;
void vertex(){
	// The baked cutouts occupy rows 50..343 (fir), 56..343 (deciduous)
	// of a 384 px plate. Fit a trapezoid with alpha/mip guards. Reproject
	// UVs and local coordinates together to preserve the original silhouette.
	float u=(UV.x-.5)*(fir?mix(.18,.75,UV.y):mix(1.15,.66,UV.y));
	float v=mix(.105,.92,UV.y);
	UV=vec2(.5+u*(1.-2.*INSTANCE_CUSTOM.x),v);
	habitat=INSTANCE_CUSTOM.yzw;
	vec3 side=INV_VIEW_MATRIX[0].xyz;
	side=normalize(vec3(side.x,0.,side.z));
	vec3 centre=MODEL_MATRIX[3].xyz;
	vec3 point=centre+side*(13.4*u*length(MODEL_MATRIX[0].xyz));
	point.y+=((.5-v)*13.4+5.24)*length(MODEL_MATRIX[1].xyz);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.);
	NORMAL=vec3(0.,1.,0.);
}
void fragment(){
	vec4 c=texture(plate,UV);
	ALPHA=c.a;
	ALPHA_SCISSOR_THRESHOLD=.215;
	float rime=smoothstep(.024,.15,c.g)*smoothstep(.12,.48,1.-UV.y);
	float snow=(fir?load_snow:.07)*rime*habitat.x;
	vec3 leaf=c.rgb*mix(vec3(1.03,1.01,.93),vec3(.77,1.11,1.09),habitat.y)*(.89+.34*habitat.z);
	ALBEDO=mix(leaf,vec3(.51,.58,.64),snow*.83);
	ROUGHNESS=.84;
}
