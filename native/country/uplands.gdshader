shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;
// Baked linear mineral/vegetation tint + signed elevation (metres). Sample
// by integer coordinate: a 200 m relocation changes neither phase nor height.
uniform sampler2D topography : filter_nearest,repeat_disable;
uniform vec2 centre;
varying vec3 cover;
varying float span;
void vertex(){
	vec2 site=centre+VERTEX.xz;
	ivec2 cell=ivec2(round((site-vec2(-4950.,-2650.))/25.))+ivec2(38);
	cell=clamp(cell,ivec2(0),textureSize(topography,0)-ivec2(1));
	vec4 survey=texelFetch(topography,cell,0);
	span=length((MODEL_MATRIX*vec4(VERTEX,1.)).xz-CAMERA_POSITION_WORLD.xz);
	// The streamed mesh also has a 25 m stride. Tuck the duplicate
	// strip below it until its stitched outskirts are passed.
	float settle=1.-smoothstep(940.,1240.,span);
	VERTEX.y=survey.a-.35-2.1*settle;
	cover=survey.rgb;
	NORMAL=vec3(0.,1.,0.);
}
void fragment(){
	if(span<875.)discard;
	ALBEDO=cover;
	ROUGHNESS=.94;
}
