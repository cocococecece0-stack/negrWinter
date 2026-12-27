shader_type spatial;
// UV.x is a per-face finish ID. No alpha sorting, screen copy or extra lights.
uniform sampler2D plaster : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D metal : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_arm : filter_linear_mipmap, repeat_enable;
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
		light = tint*1.8;
		rough = .27;
	} else if (finish == 4.) {
		rough = .93;
	} else if (detail>0.) {
		vec2 st = metres;
		tint *= mix(1.,.46+1.27*texture(plaster,st).r,detail);
		normal = texture(plaster_n,st).rgb;
		arm = texture(plaster_arm,st).rg;
		if (finish == 5.) rough = .54;
	}
	ALBEDO = tint;
	ROUGHNESS = mix(rough,clamp(arm.g,.2,.94),detail*.6);
	METALLIC = shiny;
	AO = mix(1.,arm.r,detail);
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = detail*.43;
	EMISSION = light;
}
