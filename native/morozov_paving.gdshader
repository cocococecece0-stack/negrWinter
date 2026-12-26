shader_type spatial;

// One material for the entire street batch. Each box face has a constant
// orientation, so one planar sample suffices even for vertical metal panels.
uniform sampler2D asphalt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_r : repeat_enable, filter_linear_mipmap;
uniform sampler2D metal : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_r : repeat_enable, filter_linear_mipmap;
uniform sampler2D snow : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D snow_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cement : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cement_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float rain_wetness : hint_range(0.,1.) = 0.;
varying flat float kind;
varying vec2 metres;
varying vec3 tint;
void vertex(){
	kind = round(INSTANCE_CUSTOM.r * 4.);
	tint = COLOR.rgb;
	vec3 pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 axis = abs(NORMAL.y)>.5 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	vec3 across = cross(axis,NORMAL);
	metres = vec2(dot(pos,across),dot(pos,axis));
	TANGENT = across;
	BINORMAL = axis;
}
void fragment(){
	float near_detail = 1.-smoothstep(30.,92.,length(VERTEX));
	vec3 colour = tint;
	float rough = .84;
	vec3 bump = vec3(.5,.5,1.);
	float strength = .48;
	if(kind > .5 && kind < 1.5){
		vec2 st = metres * .44;
		colour = texture(asphalt,st).rgb * vec3(.81,.89,.96);
		float damp = smoothstep(.35,.74,texture(asphalt_r,metres*.071).r);
		rough = mix(.21,.72,texture(asphalt_r,st).r) * mix(1.,.65,damp);
		colour *= 1.-.23*damp;
		bump = texture(asphalt_n,st).rgb;
		strength = .67;
		float puddle = smoothstep(.35,.68,texture(asphalt_r,metres*.035).r)*rain_wetness;
		rough = mix(rough,.075,puddle);
		colour *= mix(1.,.56,puddle);
		strength *= 1.-.85*puddle;
	} else if(kind > 1.5 && kind < 2.5){
		vec2 st = metres*.52;
		colour *= .63 + .56*texture(snow,st).rgb;
		bump = texture(snow_n,st).rgb;
		rough = .92;
		strength = .28;
	} else if(kind > 2.5 && kind < 3.5){
		vec2 st = metres*.56;
		float grain = dot(texture(metal,st).rgb,vec3(.21,.72,.07));
		colour *= .68 + 1.7*grain;
		bump = texture(metal_n,st).rgb;
		rough = .26+.55*texture(metal_r,st).r;
		METALLIC = .28;
	} else if(kind > 3.5){
		vec2 st = metres*.48;
		colour *= .48+1.35*texture(cement,st).rgb;
		bump = texture(cement_n,st).rgb;
		rough = .79;
	}
	ALBEDO = colour;
	ROUGHNESS = rough;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = strength*near_detail;
}
