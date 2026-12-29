shader_type spatial;
uniform sampler2D wood : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D wood_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D wood_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D wall : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D wall_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D wall_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D metal : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D metal_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D metal_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D slate : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D slate_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D slate_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float wetness;
uniform float beacon;
varying float foot;
varying float elevation;
void vertex(){
	foot=VERTEX.y;
	elevation=(MODEL_MATRIX*vec4(VERTEX,1.)).y;
}
void fragment(){
	int plate=int(round(COLOR.r*5.));
	vec2 t=UV/2.;
	vec3 col;
	vec3 orm;
	if(plate==0){
		col=texture(wood,t).rgb;
		NORMAL_MAP=texture(wood_n,t).rgb;
		orm=texture(wood_arm,t).rgb;
	}else if(plate==1){
		col=texture(wall,t).rgb;
		NORMAL_MAP=texture(wall_n,t).rgb;
		orm=texture(wall_arm,t).rgb;
	}else if(plate==3){
		col=texture(slate,t).rgb;
		NORMAL_MAP=texture(slate_n,t).rgb;
		orm=texture(slate_arm,t).rgb;
	}else{
		col=texture(metal,t).rgb;
		if(plate==4)col=vec3(.34,.064,.026)*(.43+col.b*2.1);
		NORMAL_MAP=texture(metal_n,t).rgb;
		orm=texture(metal_arm,t).rgb;
		if(plate==5)EMISSION=vec3(1.,.56,.22)*(foot>22.?beacon:.86);
	}
	float crust=1.-smoothstep(.02,.7,foot);
	ALBEDO=col*(1.-.22*wetness)*(1.-.21*crust);
	ROUGHNESS=clamp(orm.g,plate==2?.25:.63,.93)*(1.-.29*wetness);
	AO=orm.r*(1.-.37*crust);
	METALLIC=plate==2?max(.62,orm.b):orm.b*.1;
	NORMAL_MAP_DEPTH=1.-smoothstep(25.,94.,length(VERTEX));
}
