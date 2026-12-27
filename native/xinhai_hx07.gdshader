shader_type spatial;
// HX-07 uses one draw surface. The integer part of U is the finish
// from hx07.py. UVs span .29 units per metre in the tangent plane.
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

void vertex(){
	finish = floor(UV.x);
	plate = vec2(fract(UV.x),UV.y) / (.29 * 2.5);
	enamel = COLOR.rgb;
	// Undo the workplane transform in tools/shipyard/hx07.py.
	float deck_y = -VERTEX.z*cos(.431)+(VERTEX.y-1.101)*sin(.431);
	artwork = vec2(-1.);
	if ((finish==3. || finish==7.) && NORMAL.y>.8 && VERTEX.y>.93) {
		artwork = vec2(.5+VERTEX.x*.5,.21875-.5*deck_y);
	} else if (finish==0. && NORMAL.z>.98 && VERTEX.z>.365) {
		artwork = vec2(.5+.5*VERTEX.x,.955-.5*VERTEX.y);
	} else if (finish==0. && NORMAL.x<-.98 && VERTEX.x<-.95) {
		artwork = vec2(.5+1.5*VERTEX.z,.94+1.1*(.374-VERTEX.y));
	}
}

void fragment(){
	vec3 coat = texture(steel,plate).rgb;
	vec3 orm = texture(steel_arm,plate).rgb;
	bool rubber = finish==10. || finish==1.;
	bool bare = finish==2. || finish==3.;
	bool lit = finish==6. || finish==8.;
	float wear = smoothstep(.56,.84,orm.g+.34*(1.-orm.r));
	float exposed = (finish==0. || finish==11.) ? .18*wear : 0.;
	vec3 pigment = mix(enamel,vec3(.39,.36,.31),exposed);
	ALBEDO = pigment * mix(1.,clamp(.69+2.25*coat.g,.68,1.41),rubber ? .31 : .87);
	NORMAL_MAP = texture(steel_n,plate).rgb;
	NORMAL_MAP_DEPTH = (lit || finish==7.) ? .03 : (rubber ? .18 : .48);
	AO = orm.r;
	METALLIC = bare ? .81 : .015 + exposed;
	ROUGHNESS = clamp((rubber ? .69 : (bare ? .31 : .43)) + .49*(orm.g-.5),.19,.88);
	if (finish==7.) ROUGHNESS = .14;
	if (artwork.x>=0. && artwork.y<=1. && (finish!=0. || artwork.y>=.49)) {
		vec3 masks = texture(legends,artwork).rgb;
		float ink = masks.r;
		float polish = masks.g;
		float chips = masks.b;
		bool warning = artwork.y>.86 || (artwork.x>.61 && artwork.y>.52);
		vec3 pigment_ink = warning ? vec3(1.,.53,.042) : vec3(.91,.884,.725);
		if (finish==3.) ALBEDO *= .55;
		if (finish==7.) ALBEDO = vec3(.012,.033,.036);
		ALBEDO = mix(ALBEDO,pigment_ink,ink);
		ALBEDO = mix(ALBEDO,vec3(.53,.49,.421),chips);
		ROUGHNESS = clamp(mix(ROUGHNESS,.55,ink)-.72*polish-.17*chips,.15,.92);
		METALLIC = mix(mix(METALLIC,.06,ink),.86,chips);
		EMISSION = pigment_ink*ink*((powered && finish==7.) ? .19 : 0.);
	}
	if (lit) {
		bool active = powered && (finish==8. || travelling);
		ALBEDO *= active ? .68 : .24;
		ROUGHNESS = .26;
		EMISSION = enamel * (active ? .84 : 0.);
	}
}
