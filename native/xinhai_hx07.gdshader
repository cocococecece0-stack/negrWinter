shader_type spatial;
// HX-07 uses one draw surface. The integer part of U is the finish
// from hx07.py. UVs span .29 units per metre in the tangent plane.
uniform sampler2D mill : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D mill_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D mill_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D steel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D steel_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D steel_arm : repeat_enable, filter_linear_mipmap;
// Linear atlas channels: screen print, handling polish, exposed steel.
uniform sampler2D legends : repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool powered;
uniform bool travelling;
varying vec2 artwork;
varying flat float finish;
varying vec2 plate;
varying vec3 enamel;
varying float cavity;
varying vec3 local_pos;

void vertex(){
	finish = floor(UV.x);
	plate = vec2(fract(UV.x),UV.y) / (.29 * 2.5);
	enamel = COLOR.rgb;
	cavity = COLOR.a;
	local_pos = VERTEX;
	// Undo the workplane transform in tools/shipyard/hx07.py.
	float deck_y = -VERTEX.z*cos(.431)+(VERTEX.y-1.101)*sin(.431);
	artwork = vec2(-1.);
	if ((finish==3. || finish==7. || finish==12.) && NORMAL.y>.8 && VERTEX.y>.93) {
		artwork = vec2(.5+VERTEX.x*.5,.21875-.5*deck_y);
	} else if (finish==0. && NORMAL.z>.98 && VERTEX.z>.365) {
		artwork = vec2(.5+.5*VERTEX.x,.955-.5*VERTEX.y);
	} else if (finish==0. && NORMAL.x<-.98 && VERTEX.x<-.95) {
		artwork = vec2(.5+1.5*VERTEX.z,.94+1.1*(.374-VERTEX.y));
	}
}

void fragment(){
	bool rolled = finish==3. || finish==2.;
	vec2 uv = rolled ? plate*1.37 : plate;
	vec3 coat = rolled ? texture(mill,uv).rgb : texture(steel,uv).rgb;
	vec3 orm = rolled ? texture(mill_arm,uv).rgb : texture(steel_arm,uv).rgb;
	bool rubber = finish==10. || finish==1.;
	bool bare = rolled;
	bool lit = finish==6. || finish==8.;
	float wear = smoothstep(.56,.84,orm.g+.34*(1.-orm.r));
	float exposed = (finish==0. || finish==11.) ? .18*wear : 0.;
	vec3 pigment = mix(enamel,vec3(.39,.36,.31),exposed);
	ALBEDO = pigment * mix(1.,clamp(.69+2.25*coat.g,.68,1.41),rubber ? .31 : .87);
	NORMAL_MAP = rolled ? texture(mill_n,uv).rgb : texture(steel_n,uv).rgb;
	NORMAL_MAP_DEPTH = (lit || finish==7.) ? .03 : (rubber ? .18 : .48);
	AO = orm.r*cavity;
	// Drainage at the sill and under the gland. Exposed steel stays
	// smooth except where a chipped seam has trapped water.
	float foot = 1.-smoothstep(.10,.34,local_pos.y);
	float drain = (1.-smoothstep(.016,.077,abs(local_pos.z-.214)))*step(local_pos.x,-.96);
	float rust = finish==0. ? wear*max(foot,drain)*.69 : 0.;
	ALBEDO = mix(ALBEDO,vec3(.23,.063,.014),rust);
	ALBEDO *= mix(.5,1.,cavity)*(1.-.3*foot);
	METALLIC = bare ? .81 : .015 + exposed;
	ROUGHNESS = clamp((rubber ? .69 : (bare ? .31 : .43)) + .59*(orm.g-.5)+rust*.33,.19,.88);
	if (finish==7.) ROUGHNESS = .14;
	if (artwork.x>=0. && artwork.y<=1. && (finish!=0. || artwork.y>=.49)) {
		vec3 masks = texture(legends,artwork).rgb;
		float ink = masks.r;
		float polish = masks.g;
		float chips = masks.b;
		bool warning = artwork.y>.86 || (artwork.x>.61 && artwork.y>.52);
		vec3 pigment_ink = warning ? vec3(1.,.53,.042) : vec3(.91,.884,.725);
		if (finish==3.) {
			ALBEDO *= .6;
			// Rubber boots, raised meter frame and mushroom seats.
			vec2 m = (artwork-vec2(.5,.21875))*2.;
			float boot = length(vec2(abs(m.x)-.513,m.y-.125))-.131;
			float meter = length(max(abs(m-vec2(0.,-.123))-vec2(.326,.211),vec2(0.)));
			float shade = 1.-smoothstep(0.,.042,min(boot,meter));
			ALBEDO *= 1.-.54*shade;
			AO *= 1.-.68*shade;
		}
		if (finish==7.) ALBEDO = vec3(.012,.033,.036);
		ALBEDO = mix(ALBEDO,pigment_ink,ink);
		ALBEDO = mix(ALBEDO,vec3(.53,.49,.421),chips);
		ROUGHNESS = clamp(mix(ROUGHNESS,.55,ink)-.72*polish-.17*chips,.15,.92);
		METALLIC = mix(mix(METALLIC,.06,ink),.86,chips);
		EMISSION = pigment_ink*ink*((powered && finish==7.) ? .19 : 0.);
	}
	if (lit) {
		bool on_state = powered && (finish==8. || travelling);
		ALBEDO *= on_state ? .68 : .24;
		ROUGHNESS = .26;
		EMISSION = enamel * (on_state ? .84 : 0.);
	}
}
