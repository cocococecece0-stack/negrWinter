uniform sampler2D ground_ch : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D ground_xyar : repeat_disable, filter_linear_mipmap;

// 16 wrapped pixels on all sides. Choose mips from the continuous surface,
// not the discontinuity in fract(). Clamp before a tap could see another tile.
void ground_plate(vec2 coordinates, vec2 cell, float size_m, float pixel_m, out vec4 ch, out vec4 xyar) {
	vec2 uv = (cell*768.+16.+fract(coordinates/size_m)*736.)/1536.;
	float mip = clamp(log2(max(1.,pixel_m*(736./size_m))),0.,4.);
	ch = textureLod(ground_ch,uv,mip);
	xyar = textureLod(ground_xyar,uv,mip);
}
