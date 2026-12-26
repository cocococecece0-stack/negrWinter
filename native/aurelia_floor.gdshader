shader_type spatial;
// The floor slab has its own local grid so that seams stay fixed in
// world metres even on the far side of the island.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 accent : source_color;
uniform float tile_size = 1.;
uniform bool diagonal = false;
varying vec2 metres;
void vertex() {
	metres = (MODEL_MATRIX * vec4(VERTEX,0.)).xz;
}
void fragment() {
	vec2 p = metres / tile_size;
	if (diagonal) p = vec2(p.x+p.y,p.y-p.x)*.70710678;
	vec2 uv = abs(fract(p+.5)-.5);
	float edge = .5-max(uv.x,uv.y);
	float width = max(.0005,fwidth(edge));
	float joint = 1.-smoothstep(.002-width,.006+width,edge);
	float grain = texture(stone,metres*.3).r;
	float parity = mod(dot(floor(p+.5),vec2(1.)),2.);
	float fade = 1.-smoothstep(12.,36.,length(VERTEX));
	vec3 slab = mix(vec3(.53,.48,.39),accent.rgb,.22+.19*parity);
	vec3 base = slab*(.72+.63*grain);
	float inset = 1.-smoothstep(.04-width,.048+width,1.-uv.x-uv.y);
	ALBEDO = mix(base*(1.-.67*joint*fade),vec3(.62,.36,.13),inset*fade);
	ROUGHNESS = mix(.23+.23*grain,.74,joint*fade);
	METALLIC = .72*inset*fade;
}
