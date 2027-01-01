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
uniform bool millinery=false;
instance uniform float powder : instance_index(2) = 0.;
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
	float detail=1.-smoothstep(.19,.64,width);
	// Alternating loops meet in a knitted wale. The derivative mask
	// also removes the seam thread when it no longer covers a pixel.
	float loop=abs(fract(cell.x)-.5)*.68;
	float rib=cos(TAU*cell.x);
	float yarn=cos(TAU*(cell.y+loop));
	// Break repeating rows with the existing fibre scan; the folded
	// edge gets contact shade, not a bright outline at grazing angles.
	float pattern=(rib*.077+yarn*.054)*detail*knit*(.66+.58*grain);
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
	if(millinery){
		// A double turn on the woollen cuff, a seam round the selvedge
		// on the open hood. Derivatives follow each garment's UVs.
		float edge=min(uv.x,1.-uv.x);
		float aa=max(.003,fwidth(uv.y));
		float fold=1.-smoothstep(.005,.011+aa,abs(uv.y-.702));
		float bound=1.-smoothstep(.012,.035+fwidth(uv.x),edge);
		welt=knit>.9?fold:bound;
		stitch=knit>.9?1.-smoothstep(.002,.005+aa,abs(uv.y-.742)):
			1.-smoothstep(.004,.008+fwidth(uv.x),abs(edge-.038));
		stitch*=.52*detail*(.53+.47*cos(TAU*(knit>.9?cell.x:cell.y)));
		if(knit>.9) pattern+=.045*detail*rib*smoothstep(.707,.75,uv.y);
	}
	float rim=1.-abs(dot(VIEW,NORMAL));
	float nap=knit*rim*rim;
	ALBEDO=tint*(.72+.65*grain+pattern+.13*nap+.42*stitch-.21*welt);
	ROUGHNESS=clamp(response.x+.19*(orm_value.g-.5)+.06*pattern+.06*stitch,.43,.97);
	AO=(.86+.14*orm_value.r)*(1.-.23*welt);
	SPECULAR=response.y;
	METALLIC=0.;
	vec3 micro=texture(fibres,at).rgb;
	if(powder>0.){
		float up=(mat3(INV_VIEW_MATRIX)*NORMAL).y;
		float dust=powder*smoothstep(.53,.95,up)*smoothstep(.05,.26,grain-.24*pattern);
		ALBEDO=mix(ALBEDO,vec3(.58,.66,.76),.37*dust);
		ROUGHNESS=mix(ROUGHNESS,.95,dust);
	}
	micro.xy=clamp(micro.xy+vec2(-sin(TAU*cell.x)*.045,-sin(TAU*cell.y)*.018)*detail*knit,vec2(.01),vec2(.99));
	NORMAL_MAP=micro;
	NORMAL_MAP_DEPTH=(.62+.14*knit)*(1.-smoothstep(6.,17.,length(VERTEX)));
}
