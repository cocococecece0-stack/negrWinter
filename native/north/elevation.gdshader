shader_type spatial;
#include "res://native/morozov_facades/rooms.gdshaderinc"
uniform sampler2D slab : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slab_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D slab_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D metal : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D render_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D render_map_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D render_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D water_spots : filter_linear_mipmap, repeat_enable;
uniform bool steel;
uniform float night;
varying vec3 pos;
void vertex(){
	pos = VERTEX;
}
void fragment(){
	int slot = int(round(UV2.x));
	vec3 tint = vec3(.74);
	vec3 normal = vec3(.5,.5,1.);
	vec3 arm = vec3(1.,.78,0.);
	vec2 uv = UV;
	if (slot==0 || slot==9 || slot==10){
		if (slot==9){
			uv /= 3.;
			tint = texture(slab,uv).rgb;
			normal = texture(slab_n,uv).rgb;
			arm = texture(slab_arm,uv).rgb;
		} else if (slot==0){
			uv /= 2.09;
			tint = .08+texture(slab,uv).rgb*2.7+texture(render_map,UV).rgb*.42;
			normal = texture(slab_n,uv).rgb;
			arm = texture(slab_arm,uv).rgb;
		} else {
			tint = texture(render_map,uv).rgb;
			normal = texture(render_map_n,uv).rgb;
			arm = texture(render_arm,uv).rgb;
		}
		float drips = texture(water_spots,uv*vec2(1.3,.61)).r;
		float dirt = (1.-smoothstep(.0,.96,pos.y))*(.36+.4*arm.g);
		dirt += .19*drips*(1.-smoothstep(.0,2.6,pos.y));
		float under = 1.-smoothstep(0.,.35,abs(mod(pos.y,3.15)-.045));
		tint *= 1.-.18*under*drips;
		tint *= mix(vec3(1.03,.98,.87),vec3(.28,.235,.21),dirt);
		arm.g = max(.67,arm.g);
	} else if (slot==1){
		tint = vec3(.051,.043,.035);
	} else if (slot==3 || slot==4){
		uv /= steel ? vec2(2.,1.) : vec2(2.5);
		tint = texture(metal,uv).rgb;
		tint = (tint.rgg+.05)*(slot==4 ? vec3(.32,.75,.61) : vec3(.53,.49,.46));
		normal = texture(metal_n,uv).rgb;
		arm = texture(metal_arm,uv).rgb;
		arm.g = clamp(arm.g,.43,.86);
		arm.b = min(arm.b,.4);
	} else if (slot==5 || slot==6){
		// Recessed glazing, curtains behind a single opaque pass.
		vec2 room = uv + .11*VIEW.xy;
		float folds = .83+.17*sin(room.x*39.+UV2.y*14.)+.08*cos(room.x*7.);
		float blind = smoothstep(.94,1.01,fract(room.y/3.15)+.25);
		float sky = smoothstep(-.3,.38,(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL)).y);
		tint = mix(vec3(.036,.054,.067),vec3(.235,.33,.41),sky);
		float marks = texture(water_spots,uv*.8).r;
		tint *= .86+.29*marks;
		arm.g = .17+.37*marks;
		float range_m = length(VERTEX);
		float near = 1.-smoothstep(24.,65.,range_m);
		vec2 frame = fract(vec2(uv.x*.5,pos.y/3.15));
		vec3 interior = interior_at(frame,-VIEW.xy/max(.34,dot(NORMAL,VIEW)),UV2.y+floor(pos.y/3.15)*.137,.002*range_m,near);
		tint = mix(tint,interior*.35,.29*near);
		if(slot==6){
			EMISSION = vec3(1.,.60,.29)*folds*UV2.y*(1.-.54*blind)*(.30+night*.89)*mix(vec3(.62),.17+interior*1.46,near);
		}
	} else if(slot==8){
		EMISSION = vec3(1.,.68,.39)*(1.2+night);
	} else if(slot==7){
		tint = vec3(.8,.87,.94);
	}
	ALBEDO = tint*UV2.y;
	ROUGHNESS = arm.g;
	METALLIC = arm.b;
	AO = arm.r;
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = .53;
}
