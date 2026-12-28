shader_type spatial;
// The floor slab has its own local grid so that seams stay fixed in
// world metres even on the far side of the island.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D stone_arm : repeat_enable, filter_linear_mipmap;
uniform vec4 accent : source_color;
uniform float tile_size = 1.;
uniform bool diagonal = false;
varying vec2 metres;
void vertex() {
	BINORMAL = abs(NORMAL.y)>.5 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = cross(BINORMAL,NORMAL);
	vec3 pos = (MODEL_MATRIX * vec4(VERTEX,0.)).xyz;
	metres = vec2(dot(pos,TANGENT),dot(pos,BINORMAL));
}
void fragment() {
	vec2 p = metres / tile_size;
	if (diagonal) p = vec2(p.x+p.y,p.y-p.x)*.70710678;
	vec2 uv = abs(fract(p+.5)-.5);
	float edge = .5-max(uv.x,uv.y);
	float width = max(.0005,fwidth(edge));
	float joint = 1.-smoothstep(.002-width,.006+width,edge);
	// Keep the vein size at 1.5 m even where the brass grid turns.
	vec2 slab_id = floor(p+.5);
	vec2 offset = fract(mat2(vec2(.373,.713),vec2(.323,.136))*slab_id);
	vec2 scan = metres/1.5+offset;
	vec2 dx = dFdx(metres)/1.5;
	vec2 dy = dFdy(metres)/1.5;
	vec3 vein = textureGrad(stone,scan,dx,dy).rgb;
	vec2 arm = textureGrad(stone_arm,scan,dx,dy).rg;
	float parity = mod(dot(floor(p+.5),vec2(1.)),2.);
	float fade = 1.-smoothstep(12.,36.,length(VERTEX));
	vec3 slab = mix(vec3(.53,.48,.39),accent.rgb,.22+.19*parity);
	vec3 base = vein*mix(vec3(1.),slab*2.25,.46);
	float inset = 1.-smoothstep(.04-width,.048+width,1.-uv.x-uv.y);
	ALBEDO = mix(base*(1.-.26*joint*fade),vec3(.62,.36,.13),inset*fade);
	AO = mix(1.,arm.r*(1.-.28*joint),fade);
	NORMAL_MAP = textureGrad(stone_n,scan,dx,dy).rgb;
	NORMAL_MAP_DEPTH = .59*fade*(1.-inset);
	ROUGHNESS = mix(clamp(.73*arm.g,.28,.63),.74,joint*fade);
	METALLIC = .72*inset*fade;
}
