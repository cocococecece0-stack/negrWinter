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
uniform sampler2D frost : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D frost_n : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D frost_arm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float wetness;
uniform float beacon;
varying float foot;
varying float patina;
void vertex(){
	foot=VERTEX.y;
	patina=fract(dot(MODEL_MATRIX[3].xz,vec2(.325,.771)));
}
void fragment(){
	int plate=int(round(COLOR.r*5.))+(COLOR.g<.5?6:0);
	vec2 t=UV/2.;
	vec3 col;
	vec3 orm;
	if(plate==6){
		col=texture(frost,t).rgb*.89;
		NORMAL_MAP=texture(frost_n,t).rgb;
		orm=texture(frost_arm,t).rgb;
		orm.g=clamp(orm.g,.86,.97);
	}else if(plate==7){
		col=vec3(.017,.036,.054);
		orm=vec3(.97,.085,0.);
		NORMAL_MAP=vec3(.5,.5,1.);
	}else if(plate==0 || plate==8 || plate==9){
		col=texture(wood,t).rgb;
		NORMAL_MAP=texture(wood_n,t).rgb;
		orm=texture(wood_arm,t).rgb;
		vec3 washed=mix(vec3(.65,.81,.75),vec3(.78,.42,.29),patina);
		vec3 dry=mix(vec3(.42,.38,.29),vec3(.34,.49,.52),patina);
		if(plate==8)col=vec3(.39,.38,.29)*(.55+col.r*1.52);
		else if(plate==9)col=mix(col*washed,dry,.42)*(.52+col.r*1.73);
		else col*=mix(vec3(.69,.84,.82),vec3(1.18,.87,.76),patina);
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
		if(plate==4)col=mix(vec3(.26,.058,.027),vec3(.13,.18,.17),patina)*(.43+col.b*2.1);
		NORMAL_MAP=texture(metal_n,t).rgb;
		orm=texture(metal_arm,t).rgb;
		if(plate==5)EMISSION=vec3(1.,.56,.22)*(foot>22.?beacon:.86);
	}
	float crust=1.-smoothstep(.02,.7,foot);
	ALBEDO=col*(1.-.22*wetness)*(1.-.21*crust);
	ROUGHNESS=plate==7?.089:clamp(orm.g,plate==2?.25:.63,.94)*(1.-.29*wetness);
	AO=orm.r*(1.-.37*crust);
	METALLIC=plate==2?max(.62,orm.b):orm.b*.1;
	NORMAL_MAP_DEPTH=1.-smoothstep(25.,94.,length(VERTEX));
}
