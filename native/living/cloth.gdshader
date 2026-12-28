shader_type spatial;
render_mode cull_disabled;
uniform sampler2D weave : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fibres : hint_normal,filter_linear_mipmap,repeat_enable;
uniform sampler2D orm : filter_linear_mipmap,repeat_enable;
uniform vec3 coat : source_color;
uniform vec3 skin : source_color;
uniform vec3 hair : source_color;
varying flat float lane;
varying vec2 st;
varying vec3 local;
void vertex(){
	lane=floor(UV.x*.5);
	st=vec2(mod(UV.x,2.),UV.y);
	local=VERTEX;
}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 base=coat;
	float rough=.76;
	vec3 n=vec3(.5,.5,1.);
	float ao=1.;
	if(lane==0. || lane==3. || lane==5.){
		vec3 arm=texture(orm,st).rgb;
		float grain=texture(weave,st).g;
		n=texture(fibres,st).rgb;
		if(lane==3.)base=vec3(.037,.044,.056);
		if(lane==5.)base=mix(coat,vec3(.024,.02,.019),.74);
		base*=.66+2.3*grain;
		rough=clamp(.33+.64*arm.g,.59,.94);
		ao=arm.r;
	}else if(lane==1.){
		base=skin;
		rough=.52;
		float cheeks=smoothstep(.029,.063,abs(local.x))*(1.-smoothstep(.015,.043,abs(local.y-1.595)));
		base*=vec3(1.,1.-.15*cheeks,1.-.09*cheeks);
		ao=.68+.32*smoothstep(1.501,1.598,local.y);
	}else if(lane==2.){base=hair;rough=.64;}
	else if(lane==4.){base=vec3(.019,.017,.016);rough=.434;}
	else if(lane==6.){base=vec3(.88,.328,.025);rough=.32;}
	else if(lane==7.){base=vec3(.61,.57,.49);rough=.48;}
	else {base=skin*vec3(.71,.34,.38);rough=.45;}
	ALBEDO=base;
	AO=ao;
	NORMAL_MAP=n;
	NORMAL_MAP_DEPTH=.55*(1.-smoothstep(3.,17.,length(VERTEX)));
	ROUGHNESS=rough;
}
