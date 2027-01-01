shader_type spatial;
render_mode cull_disabled;
// Reuse the licensed, resident trim maps. The knitted rib and opposing
// yarn diagonals are procedural in UV, so no new image/texture allocation.
uniform sampler2D weave : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fibres : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D orm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 tint : source_color;
uniform float knit=1.;
uniform vec2 response=vec2(.89,.19);
uniform bool facing=false;
uniform vec2 threads=vec2(48.,36.);
uniform float grain_scale=3.;
void fragment(){
	// Godot 4.7.2 cull_disabled already orients the back face normal.
	vec2 uv=UV;
	vec2 at=uv*vec2(.29,1.)*grain_scale;
	float grain=dot(texture(weave,at).rgb,vec3(.28,.55,.17));
	vec3 orm_value=texture(orm,at).rgb;
	vec2 cell=uv*threads;
	// Two strands and a softer knitted valley. Fade the procedural ribs
	// before they become subpixel instead of aliasing in a moving crowd.
	float width=max(length(fwidth(cell)),.001);
	float detail=1.-smoothstep(.24,.82,width);
	// Alternating loops meet in a knitted wale. The derivative mask
	// also removes the seam thread when it no longer covers a pixel.
	float loop=abs(fract(cell.x)-.5)*.68;
	float rib=cos(TAU*cell.x);
	float yarn=cos(TAU*(cell.y+loop));
	float pattern=(rib*.12+yarn*.046)*detail*knit;
	float stitch=0.;
	float welt=0.;
	if(facing){
		float edge=min(uv.x,1.-uv.x);
		float footprint=max(fwidth(uv.x),.002);
		float row=1.-smoothstep(.012,.012+footprint,abs(edge-.18));
		float dash=smoothstep(-.56,.03,cos(TAU*cell.y));
		stitch=row*dash*(1.-smoothstep(.29,.66,fwidth(cell.y)));
		welt=1.-smoothstep(.012,.1+footprint,edge);
	}
	float rim=1.-abs(dot(VIEW,NORMAL));
	float nap=knit*rim*rim;
	ALBEDO=tint*(.76+.52*grain+pattern+.23*nap+.54*stitch-.15*welt);
	ROUGHNESS=clamp(response.x+.19*(orm_value.g-.5)+.06*pattern+.06*stitch,.43,.97);
	AO=(.86+.14*orm_value.r)*(1.-.23*welt);
	SPECULAR=response.y;
	METALLIC=0.;
	vec3 micro=texture(fibres,at).rgb;
	micro.xy=clamp(micro.xy+vec2(-sin(TAU*cell.x)*.045,-sin(TAU*cell.y)*.018)*detail*knit,vec2(.01),vec2(.99));
	NORMAL_MAP=micro;
	NORMAL_MAP_DEPTH=(.62+.14*knit)*(1.-smoothstep(6.,17.,length(VERTEX)));
}
