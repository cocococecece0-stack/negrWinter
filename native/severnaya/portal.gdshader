shader_type spatial;
#include "res://native/morozov_facades/atlas.gdshaderinc"

uniform sampler2D masonry_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D masonry_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D masonry_arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cladding_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cladding_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cladding_arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D joinery_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D joinery_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D joinery_arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D snow_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D contact : filter_linear_mipmap, repeat_disable;
uniform sampler2D stains : filter_linear_mipmap, repeat_enable;
uniform sampler2D town : source_color, filter_linear_mipmap, repeat_enable;
uniform float night;
uniform float frost = .36;
varying flat int slot;
varying vec2 metres;
varying vec3 local_m;

void vertex() {
	slot = int(round(UV.x/64.));
	metres = vec2(UV.x-64.*float(slot),UV.y-1.);
	local_m = VERTEX;
	// Match the projection in portal.py, including the horizontal caps.
	vec3 axis = abs(NORMAL.y)>.91 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(axis,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
}

void fragment() {
	float distance_m = length(VERTEX);
	float near = 1.-smoothstep(17.,49.,distance_m);
	float micro = 1.-smoothstep(2.,9.,distance_m);
	vec2 st = metres;
	float spill = texture(stains,st*vec2(.89,.167)+local_m.zy*.033).r;
	float spots = texture(stains,st*.83).r;
	float contact_ao = texture(contact,clamp(UV2,vec2(.001),vec2(.999))).r;
	float grime = 1.-smoothstep(.04,1.15,local_m.y-.27*spill);
	float level = mod(local_m.y-1.45,2.9);
	float band = exp(-abs(level-.749)*3.23);
	float wash = smoothstep(.12,.64,.75*spill+.32*spots+.24*band);
	float fresnel = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),5.);
	vec3 albedo;
	vec3 orm;
	vec3 normal;
	float depth = 1.17;
	vec3 emission = vec3(0.);
	if (slot==0) {
		PlateUV a = plate_uv(st/4.,0);
		vec3 scan = plate_colour(masonry_diffuse,a);
		orm = plate_detail(masonry_arm,a);
		normal = plate_detail(masonry_nor_gl,a);
		// Lime leaching beneath the coping and damp drip lines. Fine pores
		// use the same scanned relief at a second, close-only frequency.
		if (micro>.01) {
			PlateUV b = plate_uv(st*1.316,3);
			normal.rg += (plate_detail(masonry_nor_gl,b).rg-.5)*(.42*micro);
		}
		float lime = smoothstep(.29,.68,spots+.23*band-.22*wash);
		albedo = scan*vec3(.83,.794,.685)*(1.-.39*wash)+vec3(.098)*lime;
		orm.g = mix(.70+.19*orm.g,.42+.15*orm.g,wash*.86);
	} else if (slot==4) {
		// Dirty wired glass. Correct the reflection ray for the finite
		// courtyard so the shop and opposite wing move with the viewer.
		PlateUV a = plate_uv(st/1.6,3);
		vec3 window = plate_colour(joinery_diffuse,a);
		orm = plate_detail(joinery_arm,a);
		normal = plate_detail(joinery_nor_gl,a);
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		vec3 t = (vec3(10.85,14.,22.)-sign(ray)*local_m)/max(abs(ray),vec3(.001));
		vec3 hit = local_m+ray*min(t.x,min(t.y,t.z));
		vec3 dir = normalize(hit-vec3(0.,4.,9.));
		vec2 uv = vec2(atan(dir.z,dir.x)*.15915494+.5,
			clamp(.25-.15915494*asin(clamp(dir.y,-.99,.99)),.035,.465)+.5*night);
		float rim = 1.-smoothstep(.93,1.38,level-.16*spots);
		float film = clamp(.58*rim+.37*spots+.32*(frost-.36),0.,1.);
		vec3 view = textureLod(town,uv,1.05+film*2.2+distance_m*.032).rgb;
		float light = step(.68,fract(floor(local_m.y/2.9)*.386+sign(local_m.x)*.317));
		vec3 backing = vec3(.036,.106,.127)*(.51+window.g);
		albedo = mix(backing,vec3(.365,.449,.458),film*.34);
		emission = view*(.155+.52*fresnel)*(1.-.76*film)*mix(vec3(.62,.81,.9),vec3(.23,.31,.47),night);
		emission += light*night*vec3(.47,.246,.104)*(.69+.31*window.r);
		orm.g = mix(.052+.065*orm.g,.44,film);
		orm.b *= .025;
		depth = .14+.51*film;
	} else if (slot==5) {
		albedo = clamp(texture(snow_diffuse,st*.5).rgb,vec3(.51),vec3(.76,.784,.82));
		normal = texture(snow_nor_gl,st*.5).rgb;
		orm = texture(snow_arm,st*.5).rgb;
		orm.g = .85+.13*orm.g;
	} else if (slot==8) {
		PlateUV a = plate_uv(st/.762,2);
		albedo = mix(plate_colour(joinery_diffuse,a),vec3(.26,.114,.057),.46);
		normal = plate_detail(joinery_nor_gl,a);
		orm = plate_detail(joinery_arm,a);
		orm.g = .41+.19*orm.g;
	} else {
		bool rusty = slot==2;
		PlateUV a = plate_uv(st*.5,1);
		vec3 sheet = rusty ? plate_colour(joinery_diffuse,a) : plate_colour(cladding_diffuse,a);
		normal = rusty ? plate_detail(joinery_nor_gl,a) : plate_detail(cladding_nor_gl,a);
		orm = rusty ? plate_detail(joinery_arm,a) : plate_detail(cladding_arm,a);
		float bare = smoothstep(.36,.75,spots+.22*spill);
		vec3 enamel = slot==1 ? vec3(.045,.158,.148) : vec3(.032,.051,.061);
		if (slot==6) enamel = vec3(.37,.409,.425);
		albedo = enamel*clamp(.43+sheet.r*3.46,.44,1.49);
		albedo = mix(albedo,sheet*(rusty ? vec3(1.08,.73,.55) : vec3(.45)),rusty ? .93 : .21*bare);
		orm.b = rusty ? .09*orm.b : (slot==6 ? .63+.34*orm.b : .12*orm.b+.31*bare);
		orm.g = rusty ? .8+.15*orm.g : .184+.113*orm.g+.19*wash;
		if (slot==7) {
			albedo = vec3(.58,.512,.36);
			emission = vec3(1.,.73,.427)*(1.47+night*1.1);
			orm.b = 0.;
		}
	}
	// Green panels keep their original anchors and UV2 contact bake.
	float course = fract((local_m.y-1.45)/2.9);
	float drip = smoothstep(.26,.64,spots+.15*spill)*(1.-smoothstep(.01,.34,course));
	if (slot==1 || slot==6) {
		float edge = near*drip;
		albedo = mix(albedo,vec3(.19,.085,.046),.36*edge);
		orm.g = mix(orm.g,.76,edge);
		albedo = mix(albedo,vec3(.51,.59,.67),frost*wash*edge*.29);
	}
	float dirt = grime*(.22+.46*spill);
	float occlusion = mix(1.,contact_ao,.7);
	ALBEDO = albedo*(1.-dirt)*(.63+.37*occlusion);
	METALLIC = clamp(orm.b*(1.-dirt),0.,1.);
	ROUGHNESS = clamp(orm.g,.04,.98);
	AO = occlusion*orm.r*(1.-dirt*.53);
	NORMAL_MAP = clamp(normal,vec3(.01),vec3(.99));
	NORMAL_MAP_DEPTH = depth*near;
	EMISSION = emission;
}
