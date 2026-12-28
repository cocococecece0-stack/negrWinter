// One UV period in metres. Layer order and native scan widths in sources.json.
// Albedo is sRGB. Alpha is linear cavity occlusion, not transparency. The
// second array stores tangent XY and roughness without colour conversion.
uniform sampler2DArray plate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray finish_map : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray rooms : source_color, repeat_disable, filter_linear_mipmap;
uniform float rain = 0.;

float repeat_metres(float layer) {
	if(layer==0.) return 1.9;
	if(layer==1.) return 1.27;
	if(layer==2.) return 1.;
	if(layer==3.) return 2.;
	if(layer==4.) return 2.43;
	if(layer==5.) return 3.;
	return layer==6. ? 1.2 : 1.7;
}

// The image sits behind the reveal. Off-axis views move the back plane
// relative to the glass, then see the darker side of the recess. Array
// layers isolate all sixteen CC0 projections, including the smallest mips.
vec3 room_plate(vec2 pane, vec2 slope, float id) {
	vec2 uv = (pane-.5)*vec2(.824,.772)+.5+slope*.647;
	vec2 edge = min(uv,1.-uv);
	float back = smoothstep(-.022,.021,min(edge.x,edge.y));
	vec3 interior = texture(rooms,vec3(uv,id)).rgb;
	vec3 reveal = vec3(.033,.026,.021)*(1.+.96*pane.y);
	return mix(reveal,interior,back);
}
