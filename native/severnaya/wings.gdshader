shader_type spatial;
// The two low wings and the stair returns share the same metre-space trim.
// All finish tags refer to ArchitectureMesh, plus the court's room indices.
#include "res://native/morozov_facades/atlas.gdshaderinc"
#include "res://native/morozov_facades/glazing.gdshaderinc"
uniform sampler2D masonry_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D masonry_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D masonry_arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cladding_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cladding_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cladding_arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D joinery_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D joinery_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D joinery_arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cap_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cap_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cap_arm : filter_linear_mipmap_anisotropic, repeat_enable;
// One material also covers the existing six per-section MultiMeshes.
// Their visibility and collision still belong to the original state manager.
instance uniform int section_finish = -1;
instance uniform vec4 section_tint : source_color = vec4(1.);
uniform float night;
uniform float frost;
varying flat int type_id;
varying vec3 pos;
varying vec2 st;
varying vec2 aperture;
varying flat float seed;

void vertex() {
	type_id = int(floor(UV.x));
	seed = round(UV.y/16.);
	aperture = vec2((fract(UV.x)-.125)/.75,UV.y-16.*seed);
	pos = VERTEX;
	vec3 axis = abs(NORMAL.y)>.92 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(axis,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	if (section_finish>=0) {
		pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		type_id = section_finish;
		seed = 10.+mod(round(MODEL_MATRIX[3].x*3.+MODEL_MATRIX[3].y*7.),8.);
		aperture = vec2(UV.x,1.-UV.y);
		TANGENT = normalize(TANGENT);
		BINORMAL = normalize(BINORMAL);
	}
	st = vec2(dot(pos,TANGENT),-dot(pos,BINORMAL));
}

void fragment() {
	float range = length(VERTEX);
	float near = 1.-smoothstep(18.,55.,range);
	float detail = 1.-smoothstep(2.,9.,range);
	vec3 paint = section_finish>=0 ? section_tint.rgb : COLOR.rgb*COLOR.rgb;
	vec3 light = vec3(0.);
	vec3 diffuse;
	vec3 normal;
	vec3 orm;
	float depth = 1.14;
	float marks = texture(water_spots,st*.87).r;
	float run = texture(water_spots,st*vec2(1.22,.119)+vec2(pos.z*.037,.27)).r;
	float wet = 1.-smoothstep(.08,.87,pos.y-.43*run);
	if (type_id>=27 || type_id==0) {
		int cell = type_id==27 ? 1 : type_id==28 ? 2 : type_id==29 ? 3 : 0;
		float span = cell==1 ? 3. : cell==2 ? 1.85 : cell==3 ? 2.1023 : 4.;
		PlateUV a = plate_uv(st/span,cell);
		vec3 scan = plate_colour(masonry_diffuse,a);
		normal = plate_detail(masonry_nor_gl,a);
		orm = plate_detail(masonry_arm,a);
		vec3 balance = cell==1 ? vec3(.36,.18,.095) : vec3(.348,.28,.204);
		diffuse = mix(scan,paint*clamp(scan/balance,vec3(.28),vec3(1.75)),cell==1 ? .53 : .72);
		float drip = max(exp(-abs(pos.y-3.12)*2.45),exp(-abs(pos.y-5.81)*3.34));
		float lime = smoothstep(.37,.72,marks+.28*wet-.16*run);
		float stain = clamp((.47+run)*wet+.51*run*drip,.0,1.);
		diffuse *= 1.-.48*stain;
		diffuse += vec3(.105,.101,.096)*lime*(.24+wet*.57);
		orm.g = mix(.7+.19*orm.g,.41+.18*orm.g,stain);
		if (detail>.01) {
			PlateUV chips = plate_uv(st*1.2,3);
			normal.xy += .39*detail*(plate_detail(masonry_nor_gl,chips).rg-.5);
		}
	} else if (type_id>=23 || type_id==2) {
		PlateUV a = plate_uv(st/1.6,3);
		vec3 backing = plate_colour(joinery_diffuse,a);
		orm = plate_detail(joinery_arm,a);
		normal = plate_detail(joinery_nor_gl,a);
		vec2 q = type_id==2 ? vec2(.5) : clamp(aperture,vec2(.0),vec2(1.));
		vec2 edge = min(q,1.-q);
		float gasket = smoothstep(.0,.027,min(edge.x,edge.y));
		float rim = 1.-smoothstep(.0,.145,min(edge.x,edge.y));
		float ice = rim*(.27+.41*marks+.31*frost);
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		vec3 t = (vec3(20.,10.,21.)-sign(ray)*pos)/max(abs(ray),vec3(.001));
		vec3 hit = pos+ray*min(t.x,min(t.z,t.y));
		vec3 reflected = winter_reflection(normalize(hit-vec3(0.,2.9,4.)),night,.78+marks*1.16+range*.031);
		float facing = clamp(dot(VIEW,NORMAL),0.,1.);
		float f = .057+.72*pow(1.-facing,4.);
		vec2 tilt = vec2(dot(TANGENT,VIEW),dot(BINORMAL,VIEW))/max(facing,.27);
		vec3 behind = backing*.23;
		if (type_id!=2) {
			float key = .117*abs(seed-9.)+.093*floor(pos.y/3.15);
			behind = interior_at(q,tilt,type_id==26 ? -key : key,range*.002,near);
		}
		float warm = type_id>=25 ? 1. : 0.;
		diffuse = mix(vec3(.009),behind*(.17+.11*backing.g)+reflected*f,gasket);
		diffuse = mix(diffuse,vec3(.47,.57,.61),ice*.48);
		light = reflected*(.082+.49*f);
		light += warm*(vec3(.83,.495,.23)+behind*vec3(1.48,1.29,.95))*(.24+.72*night)*(1.-f);
		light *= gasket*(1.-.69*ice);
		orm.g = .054+.062*orm.g+.29*ice;
		orm.r *= 1.-.45*rim;
		orm.b *= .02;
		depth = .12+.49*ice;
	} else if (type_id==4) {
		diffuse = texture(cap_diffuse,st*.5).rgb*vec3(.91,.95,.996);
		normal = texture(cap_nor_gl,st*.5).rgb;
		orm = texture(cap_arm,st*.5).rgb;
		orm.g = .85+.13*orm.g;
	} else {
		bool oxide = type_id==6;
		bool tile = type_id==11;
		PlateUV a = plate_uv(st/(tile ? 2.105 : 2.),tile ? 0 : 1);
		vec3 scan = oxide ? plate_colour(joinery_diffuse,a) : plate_colour(cladding_diffuse,a);
		normal = oxide ? plate_detail(joinery_nor_gl,a) : plate_detail(cladding_nor_gl,a);
		orm = oxide ? plate_detail(joinery_arm,a) : plate_detail(cladding_arm,a);
		float peel = smoothstep(.47,.8,marks+.28*run+.28*wet);
		diffuse = paint*clamp(.5+scan.r*3.08,.54,1.43);
		diffuse = mix(diffuse,scan,oxide ? .79 : tile ? .65 : .17*peel);
		orm.b = tile ? orm.b : (type_id==1 ? .41 : .06)+orm.b*.31;
		orm.g = oxide ? .8+.15*orm.g : tile ? .47+.31*orm.g : .18+.12*orm.g+.24*peel;
		if (type_id==3) {
			light = paint*(.99+1.07*night);
			orm.b = 0.;
		}
	}
	float cavity = .61+.39*smoothstep(.0,.48,pos.y);
	if (abs(pos.x)<2.57 && pos.z>3. && pos.z<8.) cavity *= .48+.52*smoothstep(.46,2.08,pos.y);
	ALBEDO = diffuse*cavity;
	AO = orm.r*cavity;
	ROUGHNESS = clamp(orm.g,.04,.98);
	METALLIC = orm.b;
	NORMAL_MAP = clamp(normal,vec3(.01),vec3(.99));
	NORMAL_MAP_DEPTH = near*depth;
	EMISSION = light;
}
