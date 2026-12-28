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

// A reflection of the parallel block row across the street/canal. Work in
// city coordinates to avoid a screen copy, probe per building or sky seams.
vec3 opposite(vec3 p, vec3 n, vec3 direction, vec3 low, vec3 high) {
	vec3 sky = mix(low,high,smoothstep(.03,.74,direction.y));
	float reach = abs(n.x)>.5 ? 24. : abs(p.z)<26. ? 50. : 31.;
	vec3 hit = p+direction*reach/max(.12,dot(direction,n));
	float along = abs(n.x)>.5 ? hit.z : hit.x;
	float pier = abs(mod(along+50.,100.)-50.);
	float axis = abs(n.x)>.5 && abs(along)<50. ? 35. : 26.;
	float height = 34.+37.*fract(floor(along*.02)*.381+floor((hit.x+hit.z-along)*.02)*.587);
	float screen = (1.-smoothstep(10.,12.,abs(pier-axis)))*(1.-smoothstep(height-2.,height+2.,hit.y));
	vec2 grid = abs(fract(vec2(along/2.42,hit.y/3.15))-.5);
	float windows = (1.-smoothstep(.27,.43,grid.x))*(1.-smoothstep(.23,.4,grid.y));
	vec3 city = mix(sky,low*(.085+.19*windows),screen);
	return mix(low*vec3(.06,.09,.106),city,smoothstep(-3.,4.,hit.y));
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
