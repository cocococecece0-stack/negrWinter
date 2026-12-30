shader_type spatial;
#include "res://native/environment/conditions.gdshaderinc"
#include "bays.gdshaderinc"
#include "fixtures.gdshaderinc"
#include "res://native/living/suite.gdshaderinc"
uniform sampler2D display : source_color, filter_linear_mipmap, repeat_disable;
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
#include "res://native/vegetation/cloth.gdshaderinc"
void vertex(){
	finish = UV.x>=14. ? 14. : (UV.x>=12. ? 12. : UV.x);
	if(panel){
		float code = round(INSTANCE_CUSTOM.r*4.);
		finish = code==4. ? 0. : (code==3. ? 1. : 5.);
	}
	vec3 up = abs(NORMAL.y)>.94 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(up,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	vec3 pos = VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	metres = vec2(dot(pos,TANGENT),dot(pos,BINORMAL));
	if (!panel && finish==10. && UV.y<0.) VERTEX += lift_fabric(VERTEX,MODEL_MATRIX,TIME,-UV.y);
	seed = lot_hash(floor(MODEL_MATRIX[3].xz*.0625));
	if (!panel && UV.x<-.5){
		TANGENT = normalize(COLOR.rgb*2.-1.);
		BINORMAL = cross(NORMAL,TANGENT)*(COLOR.a*2.-1.);
		finish = -1.;
	}
}
void fragment(){
	float moisture = enclosed ? 0. : world_film.y;
	vec3 base = panel ? COLOR.rgb : COLOR.rgb*COLOR.rgb;
	vec3 glow = vec3(0.);
	float metal = 0.;
	float rough = .58;
	float shade = 1.;
	vec3 n = vec3(.5,.5,1.);
	float detail = 1.-smoothstep(19.,63.,length(VERTEX));
	if(finish==-1.) {
		fixture(UV,moisture,base,n,shade,rough,metal);
	} else if(finish==12.) {
		// Keep the projection continuous over two bays. Clamp the view ray
		// to the side reveals before offsetting into the Cycles room sheet.
		float f = max(.015,dot(NORMAL,VIEW));
		vec2 slope = vec2(-dot(TANGENT,VIEW),dot(BINORMAL,VIEW))/max(.34,f);
		vec2 pane = UV-vec2(12.,0.);
		vec2 origin = .089+.822*pane;
		float room = round(COLOR.r*3.);
		vec2 tile = vec2(mod(room,2.),floor(room*.5));
		float lod = clamp(log2(max(1.,length(VERTEX)*.166)),0.,4.);
		// Alternate a district display with a neighbouring office or shop.
		// Corner styles differ by one, so the two elevations never duplicate.
		float style = round(COLOR.g*3.);
		vec3 card;
		if (mod(style,2.)<1.) {
			vec2 delta = slope*vec2(.59,.92)*detail;
			vec2 inv = inverse_ray(delta);
			vec4 depth = room_exit(origin,delta,inv);
			vec2 face_uv = depth.w==0. ? depth.xy : (depth.w==1. ? vec2(depth.x>.5 ? 1.-depth.z : depth.z,depth.y) : vec2(depth.x,depth.z));
			card = textureLod(display,.5*(tile+clamp(face_uv,vec2(.026),vec2(.974))),lod).rgb;
			card *= (depth.w==0. ? 1. : .41)*furniture(origin,inv,room,depth.z);
		} else {
			float suite = floor(fract(seed*19.+.173*style)*16.);
			card = suite_volume(suites,pane,slope*vec2(.56,1.02)*detail,suite,lod);
			card *= mix(vec3(1.,.762,.493),vec3(.676,.864,1.),step(2.5,room));
		}
		float edge = min(min(pane.x,1.-pane.x),min(pane.y,1.-pane.y));
		float reveal = smoothstep(.0,.045,edge);
		float fresnel = pow(1.-min(1.,f),4.);
		vec3 reflection = horizon*(.095+.46*fresnel);
		base = vec3(.017,.032,.039)+card*.13*reveal;
		glow = card*reveal*(.49+night*.89)*(.79+.21*COLOR.g)*(1.-.89*fresnel)+reflection;
		rough = .096+.053*COLOR.g+.037*moisture;
		shade = .6+.4*reveal;
	} else if(finish==7.) {
		vec2 st = metres.yx*.5;
		vec3 orm = texture(oak_arm,st).rgb;
		base = texture(oak_diff,st).rgb*(.77+1.84*base);
		n = texture(oak_nor_gl,st).grb;
		rough = (.28+.43*orm.g)*(1.-.27*moisture);
		base *= 1.-.19*moisture;
		shade = orm.r;
	} else if(finish==2. && enclosed) {
		base *= .47;
		rough = .134;
		metal = .28;
	} else if(finish==2. || finish==14.) {
		vec2 v = vec2(dot(TANGENT,VIEW),dot(BINORMAL,VIEW));
		float f = clamp(dot(NORMAL,VIEW),.01,1.);
		vec2 grid = metres/vec2(4.9,3.65)+vec2(.5,-.078);
		vec2 p = finish==14. ? UV-vec2(14.,0.) : fract(grid);
		// A pane is one room even across a 4.9 m construction grid seam.
		vec2 cell = finish==14. ? vec2(floor(COLOR.a*16.),step(.5,abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).x))) : floor(grid);
		float room = lot_hash(cell+seed);
		vec2 ray = vec2(-.52,.76)*v/max(.14,f);
		float layer = floor(room*8.)+8.*step(1.,cell.y);
		float mip = clamp(log2(max(1.,length(VERTEX)*.17)),0.,5.);
		vec3 inside = suite_volume(suites,vec2(p.x,1.-p.y),ray,layer,mip);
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
		rough = .89-.19*moisture;
		base *= 1.-.17*moisture;
	} else if(finish==3.) {
		glow = base*(.42+1.68*night);
	} else if(finish==0.) {
		vec2 uv = metres/2.1023;
		vec3 orm = texture(stone_arm,uv).rgb;
		base *= .56+texture(stone_diff,uv).rgb*1.78;
		n = texture(stone_nor_gl,uv).rgb;
		rough = mix(.71+.16*orm.g,.49,moisture);
		shade = orm.r;
		if (!panel && UV.y>.5) {
			float y = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).y;
			float deposit = texture(stone_arm,uv*vec2(1.61,.116)).g;
			float footing = 1.-smoothstep(.01,.61,y+.39*(deposit-.71));
			float stain = moisture*smoothstep(.58,.89,deposit)*detail;
			base *= 1.-.34*footing-.18*stain;
			shade *= 1.-.46*footing;
			rough = mix(rough,.44,stain);
		}
	} else if(finish==1. || finish==6.) {
		vec2 uv = metres*.4;
		vec3 orm = texture(alloy_arm,uv).rgb;
		base *= .79+texture(alloy_diff,uv).g*1.43;
		n = texture(alloy_nor_gl,uv).rgb;
		rough = .21+.24*orm.g-.07*moisture;
		shade = orm.r;
		metal = mix(.72,.95,orm.b);
	} else rough = .33-.077*moisture;
	ALBEDO = base;
	EMISSION = glow;
	AO = shade;
	METALLIC = metal;
	ROUGHNESS = rough;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = detail*(finish==-1.?.94:(finish==0.?.73:.2));
}
