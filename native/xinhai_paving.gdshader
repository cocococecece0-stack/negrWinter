shader_type spatial;
// Same scanned finishes as the street batch. Only the three materials in
// Xinhai, with stone kerbs, tactile paving and a rain response on the canal.
uniform sampler2D metal : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D cement : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cement_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cement_arm : repeat_enable, filter_linear_mipmap;
uniform float rain = 0.;
uniform bool night = false;
varying flat float kind;
varying flat float top;
varying vec3 world;
varying vec2 metres;
void vertex(){
	kind = round(INSTANCE_CUSTOM.r*4.);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(12000.,0.,0.);
	top = NORMAL.y;
	BINORMAL = abs(top)>.5 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = cross(BINORMAL,NORMAL);
	metres = vec2(dot(world,TANGENT),dot(world,BINORMAL));
}
void fragment(){
	float d = length(VERTEX);
	float close_up = 1.-smoothstep(30.,92.,d);
	vec3 color = COLOR.rgb;
	float rough = .84;
	float alloy = 0.;
	vec3 bump = vec3(.5,.5,1.);
	vec2 arm = vec2(1.,rough);
	vec3 glow = vec3(0.);
	if(kind==3.){
		vec2 st = metres*.4;
		color *= .68+1.7*dot(texture(metal,st).rgb,vec3(.21,.72,.07));
		if(d<92.) bump = texture(metal_n,st).rgb;
		arm = texture(metal_arm,st).rg;
		rough = .26+.55*arm.g;
		alloy = .28;
	} else if(kind==4.){
		vec3 stone = texture(cement,metres).rgb;
		color *= .48+1.35*stone;
		rough = .79;
		if(d<92.){
			bump = texture(cement_n,metres).rgb;
			arm = texture(cement_arm,metres).rg;
			rough = mix(rough,clamp(arm.g,.36,.96),close_up);
		}
		if(top>.5 && world.y<.03){
			vec2 block = abs(mod(world.xz+50.,100.)-50.);
			vec2 course = metres*vec2(.91,1.78);
			vec2 pixel = max(fwidth(course),vec2(.009));
			course.x += floor(course.y)*.5;
			vec2 edge = .5-abs(fract(course)-.5);
			vec2 seam = (1.-smoothstep(vec2(.006),.009+pixel,edge))*.018/(.018+pixel);
			color *= mix(1.,.72+.53*stone.r,close_up)*(1.-.65*max(seam.x,seam.y)*close_up);
			if(abs(world.z)<=10. && block.x<4.02){
				float gap = abs(block.x-2.93);
				float band = 1.-smoothstep(.012,.036+pixel.x,abs(gap-.19));
				color = mix(color,vec3(.04,.105,.117),1.-smoothstep(.17,.22,gap));
				color = mix(color,vec3(.47,.235,.065),band);
				alloy = .51*band;
				rough -= .24*band;
			} else {
				float route = abs(world.z)<50. ? abs(block.y-14.) : min(block.x,block.y);
				float lane = abs(route-1.85);
				float rim = 1.-smoothstep(.14,.19+pixel.x,lane);
				float ribs = .74+.21*cos(lane*71.)*(1.-smoothstep(.01,.13,pixel.x));
				color = mix(color,vec3(.58,.32,.11)*ribs,rim*close_up);
				if(abs(world.z)>50.) color *= .72+.28*smoothstep(4.91,5.04,route);
				color *= 1.-.33*(1.-smoothstep(0.,.95,abs(abs(world.z)-10.)))*step(4.,block.x);
			}
			if(rain>0.){
				float wet = smoothstep(.27,.71,texture(cement,metres*.17).r)*rain*close_up;
				rough = mix(rough,.17,wet);
				color *= 1.-wet*.38;
			}
			if(night && abs(world.z)<25.){
				vec2 delta = vec2(mod(block.x-4.5,11.)-5.5,abs(world.z)-9.71);
				glow = vec3(.21,.078,.016)*close_up/(1.+.53*dot(delta,delta));
			}
		}
	}
	ALBEDO = color;
	AO = mix(1.,arm.r,close_up);
	METALLIC = alloy;
	EMISSION = glow;
	ROUGHNESS = rough;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = .48*close_up;
}
