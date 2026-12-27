shader_type spatial;
// UV.x is a per-face finish ID. No alpha sorting, screen copy or extra lights.
uniform sampler2D plaster : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D metal : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D ash : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float service_power = 1.0;
uniform float suite = 0.;
varying vec2 metres;
varying flat float finish;
void vertex() {
	finish = UV.x;
	vec3 axis = abs(NORMAL.y) > .92 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(axis,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	vec3 p = VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	metres = vec2(dot(p,TANGENT),dot(p,BINORMAL));
}
void fragment() {
	vec3 tint = COLOR.rgb*COLOR.rgb;
	float detail = 1.-smoothstep(16.,48.,length(VERTEX));
	float rough = .77;
	vec3 normal = vec3(.5,.5,1.);
	vec2 arm = vec2(1.,rough);
	float shiny = 0.;
	vec3 light = vec3(0.);
	if (finish == 1. || finish == 6.) {
		vec2 st = metres*.4;
		shiny = .48;
		rough = .39;
		if (detail>0.) {
			tint *= mix(1.,.72+1.6*texture(metal,st).g,detail);
			normal = texture(metal_n,st).rgb;
			arm = texture(metal_arm,st).rg;
			if (finish == 6.) {
				float corrosion = smoothstep(.36,.77,arm.g+.18*(1.-arm.r));
				tint = mix(tint,vec3(.28,.072,.022)*arm.r,corrosion*detail);
				rough = mix(.41,.94,corrosion);
				shiny *= 1.-corrosion;
			}
		}
	} else if (finish == 2.) {
		rough = .15;
		shiny = .2;
		float facing = max(dot(NORMAL,VIEW),0.);
		light = tint*(.27+.68*pow(1.-facing,3.));
	} else if (finish == 3.) {
		light = tint*(1.8*service_power);
		rough = .27;
	} else if (finish == 4.) {
		rough = .93;
	} else if (finish == 7. || finish == 8.) {
		vec2 uv = metres/1.8;
		float seam = 0.;
		float variation = 1.;
		if (finish == 8.) {
			vec2 boards = metres*vec2(.72,6.25);
			boards.x += fract(floor(boards.y)*.618);
			vec2 edge = min(fract(boards),1.-fract(boards));
			vec2 px = max(fwidth(boards),vec2(.0001));
			vec2 joint = 1.-smoothstep(vec2(0.),px+vec2(.002,.014),edge);
			seam = max(joint.x*.002/(px.x+.002),joint.y*.014/(px.y+.014));
			float seed = fract(dot(floor(boards),vec2(.412,.731)));
			uv += vec2(seed,fract(seed*7.1));
			variation = .84+.26*seed;
		}
		vec3 oak = textureLod(ash,uv,clamp(log2(max(.001,length(fwidth(metres/1.8))*1024.)),0.,9.)).rgb;
		tint *= (.47+.8*oak.r)*variation*(1.-.76*seam);
		normal = vec3(oak.gb,1.);
		rough = .63-.32*oak.r+.24*seam;
		arm = vec2(1.-.73*seam,rough);
	} else if (finish == 9.) {
		vec2 cell = metres*2.5;
		vec2 edges = min(fract(cell),1.-fract(cell));
		vec2 joint = 1.-smoothstep(vec2(.002),.013+fwidth(cell),edges);
		float grout = max(joint.x,joint.y);
		float check = mod(dot(floor(cell),vec2(1.)),2.);
		float chip = texture(plaster,metres*1.2).r;
		tint *= mix(vec3(1.),vec3(.46,.59,.57),check)*(.6+chip);
		tint = mix(tint,vec3(.105,.096,.083),grout);
		rough = .22+.24*chip+.34*grout;
		arm = vec2(1.-.35*grout,rough);
		normal = texture(plaster_n,metres).rgb;
	} else if (finish == 10.) {
		vec2 thread = metres*270.;
		float visible = 1.-smoothstep(.14,.55,length(fwidth(thread)));
		tint *= .91+.17*texture(plaster,metres*2.).r+visible*.08*sin(thread.x*6.28)*cos(thread.y*6.28);
		rough = .96;
		arm = vec2(1.,rough);
	} else if (detail>0.) {
		vec2 st = metres;
		tint *= mix(1.,.46+1.27*texture(plaster,st).r,detail);
		normal = texture(plaster_n,st).rgb;
		arm = texture(plaster_arm,st).rg;
		if (finish == 5.) rough = .54;
	}
	// Contact darkening from the actual wall and fixed furniture footprints.
	if (finish==8. || finish==9.) {
		vec2 p = vec2(metres.x,-metres.y);
		vec2 gap = vec2(3.87,3.37)-abs(p);
		float wall = min(gap.x,gap.y);
		float ambient = .58+.42*smoothstep(.0,.32,wall);
		vec2 rack = max(abs(p-vec2(-2.27,-2.86))-vec2(1.14,.31),vec2(0.));
		vec2 area = suite<2.5 ? max(abs(p-vec2(2.,-1.8))-vec2(1.35,suite>1.5 ? .93 : .455),vec2(0.))
			: max(abs(p-vec2(1.98,-2.5))-vec2(1.415,.42),vec2(0.));
		float base = min(length(rack),length(area));
		if (suite==3.) base=min(base,length(max(abs(p-vec2(-1.83,1.08))-vec2(1.35,.42),vec2(0.))));
		float shadow = ambient*(.51+.49*smoothstep(.0,.36,base));
		tint *= shadow;
		arm.r *= shadow;
	}
	ALBEDO = tint;
	ROUGHNESS = mix(rough,clamp(arm.g,.2,.94),detail*.6);
	METALLIC = shiny;
	AO = mix(1.,arm.r,detail);
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = detail*.43;
	EMISSION = light;
}
