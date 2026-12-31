shader_type spatial;
render_mode cull_disabled;
// Reuse the licensed, resident trim maps. The knitted rib and opposing
// yarn diagonals are procedural in UV, so no new image/texture allocation.
uniform sampler2D weave : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fibres : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 tint : source_color;
uniform float knit=1.;
uniform vec2 threads=vec2(48.,36.);
uniform float grain_scale=3.;
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec2 uv=UV;
	vec2 at=uv*vec2(.29,1.)*grain_scale;
	float grain=dot(texture(weave,at).rgb,vec3(.28,.55,.17));
	vec3 orm_value=texture(orm,at).rgb;
	vec2 cell=uv*threads;
	// Two strands and a softer knitted valley. Fade the procedural ribs
	// before they become subpixel instead of aliasing in a moving crowd.
	float width=max(length(fwidth(cell)),.001);
	float detail=1.-smoothstep(.24,.82,width);
	float rib=cos(TAU*cell.x);
	float yarn=cos(TAU*(cell.y+.16*abs(sin(TAU*cell.x))));
	float pattern=(rib*.12+yarn*.046)*detail*knit;
	ALBEDO=tint*(.79+.48*grain+pattern);
	ROUGHNESS=clamp(.90+.07*(orm_value.g-.5)+.022*pattern,.84,.97);
	AO=.86+.14*orm_value.r;
	SPECULAR=.19;
	METALLIC=0.;
	vec3 micro=texture(fibres,at).rgb;
	micro.xy=clamp(micro.xy+vec2(-sin(TAU*cell.x)*.045,-sin(TAU*cell.y)*.018)*detail*knit,vec2(.01),vec2(.99));
	NORMAL_MAP=micro;
	NORMAL_MAP_DEPTH=.64;
}
