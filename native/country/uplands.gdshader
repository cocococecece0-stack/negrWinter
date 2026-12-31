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
	ivec2 lim=textureSize(topography,0)-ivec2(1);
	ivec2 cell=ivec2(round((site-vec2(-4950.,-2650.))/25.))+ivec2(38);
	cell=clamp(cell,ivec2(0),lim);
	vec4 survey=texelFetch(topography,cell,0);
	span=length((MODEL_MATRIX*vec4(VERTEX,1.)).xz-CAMERA_POSITION_WORLD.xz);
	// The streamed mesh also has a 25 m stride. Tuck the duplicate
	// strip below it until its stitched outskirts are passed.
	float settle=1.-smoothstep(940.,1240.,span);
	VERTEX.y=survey.a-.35-2.1*settle;
	// The source mesh is flat; this is the grade of the same 25 m survey
	// that displaces it. One-sided differences keep the outermost row valid.
	ivec2 lo=max(cell-ivec2(1),ivec2(0)), hi=min(cell+ivec2(1),lim);
	float dx=texelFetch(topography,ivec2(hi.x,cell.y),0).a-texelFetch(topography,ivec2(lo.x,cell.y),0).a;
	float dz=texelFetch(topography,ivec2(cell.x,hi.y),0).a-texelFetch(topography,ivec2(cell.x,lo.y),0).a;
	NORMAL=normalize(vec3(-dx/(25.*float(max(hi.x-lo.x,1))),1.,-dz/(25.*float(max(hi.y-lo.y,1)))));
	// shelf.gd baked a fixed northwest sun for the miniature map. The
	// gameplay shell already sees a moving key; lift most of that baked
	// shade instead of lighting the same mountainside a second time.
	float stamp=.48+.52*max(dot(NORMAL,normalize(vec3(-.7,.75,.45))),0.);
	cover=min(vec3(.9),survey.rgb*mix(1.,1./max(.18,pow(stamp,2.2)),.76));
}
void fragment(){
	if(span<875.)discard;
	ALBEDO=cover;
	ROUGHNESS=.94;
}
