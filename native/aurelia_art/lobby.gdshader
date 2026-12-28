shader_type spatial;
#include "bays.gdshaderinc"
#include "fixtures.gdshaderinc"
uniform sampler2DArray suites : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D stone_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D alloy_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D alloy_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D alloy_arm : filter_linear_mipmap, repeat_enable;
uniform bool enclosed = false;
uniform bool panel = false;
uniform sampler2D oak_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D oak_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D oak_arm : filter_linear_mipmap, repeat_enable;
uniform vec3 horizon : source_color;
uniform float night;
uniform float wet;
varying flat float finish;
varying vec2 metres;
varying flat float seed;
void vertex(){
	finish = UV.x;
	if(panel){
		float code = round(INSTANCE_CUSTOM.r*4.);
		finish = code==4. ? 0. : (code==3. ? 1. : 5.);
	}
	vec3 up = abs(NORMAL.y)>.94 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(up,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	vec3 pos = VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	metres = vec2(dot(pos,TANGENT),dot(pos,BINORMAL));
	seed = lot_hash(floor(MODEL_MATRIX[3].xz*.0625));
	if (!panel && UV.x<-.5){
		TANGENT = normalize(COLOR.rgb*2.-1.);
		BINORMAL = cross(NORMAL,TANGENT)*(COLOR.a*2.-1.);
		finish = -1.;
	}
}
void fragment(){
	vec3 base = panel ? COLOR.rgb : COLOR.rgb*COLOR.rgb;
	vec3 glow = vec3(0.);
	float metal = 0.;
	float rough = .58;
	float shade = 1.;
	vec3 n = vec3(.5,.5,1.);
	float detail = 1.-smoothstep(19.,63.,length(VERTEX));
	if(finish==-1.) {
		fixture(UV,wet,base,n,shade,rough,metal);
	} else if(finish==7.) {
		vec2 st = metres.yx*.5;
		vec3 orm = texture(oak_arm,st).rgb;
		base = texture(oak_diff,st).rgb*(.77+1.84*base);
		n = texture(oak_nor_gl,st).grb;
		rough = .28+.43*orm.g;
		shade = orm.r;
	} else if(finish==2. && enclosed) {
		base *= .47;
		rough = .134;
		metal = .28;
	} else if(finish==2.) {
		vec2 v = vec2(dot(TANGENT,VIEW),dot(BINORMAL,VIEW));
		float f = clamp(dot(NORMAL,VIEW),.01,1.);
		vec2 grid = metres/vec2(4.9,3.65)+vec2(.5,-.078);
		vec2 p = fract(grid);
		float room = lot_hash(floor(grid)+seed);
		vec2 shift = .32*v/max(.38,f);
		vec2 uv = clamp(.12+.76*p-shift,vec2(.01),vec2(.99));
		vec3 inside = textureLod(suites,vec3(uv.x,1.-uv.y,floor(room*8.)),clamp(log2(max(.01,length(VERTEX)*.17)),0.,5.)).rgb;
		float blind = smoothstep(.66,.72,p.y+room*.27)*step(.66,room);
		inside = mix(inside,vec3(.19+.065*sin(p.y*96.)),blind);
		float fresnel = pow(1.-f,4.);
		glow = mix(vec3(1.,.669,.367),vec3(.73,.893,1.),step(.62,room))*inside*(.23+.84*night)*(.26+.74*step(.22,room))*(1.-fresnel);
		vec2 border = min(p,1.-p)*vec2(4.9,3.65);
		float reveal = smoothstep(.0,.19,min(border.x,border.y));
		glow *= .19+.81*reveal;
		glow += horizon*(.078+.31*fresnel);
		shade = .61+.39*reveal;
		base *= .25;
		rough = .105+.068*room;
		metal = .035;
	} else if(finish==10.) {
		rough = .89-.19*wet;
		base *= 1.-.17*wet;
	} else if(finish==3.) {
		glow = base*(.42+1.68*night);
	} else if(finish==0.) {
		vec2 uv = metres/2.1023;
		vec3 orm = texture(stone_arm,uv).rgb;
		base *= .56+texture(stone_diff,uv).rgb*1.78;
		n = texture(stone_nor_gl,uv).rgb;
		rough = mix(.71+.16*orm.g,.49,wet);
		shade = orm.r;
	} else if(finish==1. || finish==6.) {
		vec2 uv = metres*.4;
		vec3 orm = texture(alloy_arm,uv).rgb;
		base *= .79+texture(alloy_diff,uv).g*1.43;
		n = texture(alloy_nor_gl,uv).rgb;
		rough = .21+.24*orm.g-.07*wet;
		shade = orm.r;
		metal = mix(.72,.95,orm.b);
	} else rough = .33-.077*wet;
	ALBEDO = base;
	EMISSION = glow;
	AO = shade;
	METALLIC = metal;
	ROUGHNESS = rough;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = detail*(finish==-1.?.94:(finish==0.?.73:.2));
}
