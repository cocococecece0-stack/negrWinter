shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D alloy : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform float wind;
uniform float flare;

void vertex(){
	if(COLOR.a>.95){
		float a=UV.y;
		VERTEX.x+=a*.093*sin(TIME*3.0-7.0*a);
		VERTEX.z+=a*(wind*.41+.075*cos(12.*a-TIME*3.7));
		VERTEX.y+=a*(wind*.47+.034*sin(TIME*3.9-8.*a));
	}
}
void fragment(){
	vec2 uv=UV*vec2(1.40,2.10);
	float id=COLOR.a;
	// Cloth, leather/nylon, coated helmet, anodized metal, smoked visor, LEDs.
	// Palette authored in perceptual sRGB; RenderingDevice uses linear light.
	vec3 pigment=OUTPUT_IS_SRGB ? COLOR.rgb : pow(max(COLOR.rgb,vec3(0.)),vec3(2.2));
	ALBEDO=pigment;
	SPECULAR=.26;
	METALLIC=0.0;
	ROUGHNESS=.82;
	if(id>.56 && id<.69){
		METALLIC=.34; ROUGHNESS=.11; SPECULAR=.63;
	} else if(id>.72 && id<.90){
		EMISSION=pigment*(.35+flare*.7);
		ROUGHNESS=.30;
	} else if(id>.34 && id<.56){
		float r=texture(patina,uv).r;
		METALLIC=.46; ROUGHNESS=.38+.27*r;
		NORMAL_MAP=texture(alloy,uv).rgb;
		NORMAL_MAP_DEPTH=.075;
	} else if(id>.22 && id<.34){
		float r=texture(patina,uv).r;
		METALLIC=.12; ROUGHNESS=.4+.23*r;
	} else {
		float fiber=dot(texture(weave,uv).rgb,vec3(.21,.72,.07));
		ALBEDO *= .88+.35*fiber;
		ROUGHNESS=(id>.09 && id<.22)?(.69+.19*fiber):(.82+.11*fiber);
		NORMAL_MAP=texture(grain,uv).rgb;
		NORMAL_MAP_DEPTH=.22;
	}
}
