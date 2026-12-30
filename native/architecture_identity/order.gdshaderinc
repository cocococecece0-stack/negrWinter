#include "res://native/morozov_facades/atlas.gdshaderinc"

uniform sampler2D colour_plate : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D normal_plate : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D orm_plate : filter_linear_mipmap_anisotropic,repeat_disable;

#include "res://native/pbr_refinement/sections.gdshaderinc"
varying flat int slot;
varying vec2 metres;
varying float cavity;
varying float grade;

void vertex(){
	slot = int(UV2.x*8.);
	grade = (MODEL_MATRIX*vec4(VERTEX,1.)).y;
#ifdef TICKET_HALL
	hall_coord.xy = (VERTEX.xy - vec2(-1.23,.715))/vec2(2.46,3.49);
	hall_coord.z = mod(dot(round(MODEL_MATRIX[3].xz*4.),vec2(5.,7.)),16.);
#endif
	// Offset adjacent stacks by entire brick courses, never by individual faces.
	vec2 origin = MODEL_MATRIX[3].xz;
	// Compensate the instance scale in the projected plane. The corner
	// footprint can be rectangular and the flyer height follows its pier.
	mat3 frame = mat3(MODEL_MATRIX);
	vec2 density = vec2(length(frame*TANGENT),length(frame*BINORMAL));
	metres = UV*density + vec2(.25*floor(mod(origin.x+origin.y,13.)),0.);
	cavity = clamp(UV2.y,.45,1.);
}

void fragment(){
	int cell = slot<4 ? slot : (slot==6 ? 0 : 2);
	// Choose the source once for the entire primitive. Exactly one triplet
	// is read, with gradients taken before any non-uniform branch.
	vec2 dx = dFdx(metres);
	vec2 dy = dFdy(metres);
	vec3 diffuse, normal_tex, orm;
	float fade;
	int kind = finish_kind(slot);
	if(kind==0){
		PlateUV addr = plate_grad(metres,cell,dx,dy);
		diffuse = plate_colour(colour_plate,addr);
		normal_tex = plate_detail(normal_plate,addr);
		orm = plate_detail(orm_plate,addr);
		fade = addr.mean;
	} else {
		read_finish(kind,metres,dx,dy,diffuse,normal_tex,orm,fade);
	}
	vec3 tint = vec3(1.);
	if(slot==4) tint = vec3(1.32,.94,.44);
	if(slot==5) tint = vec3(1.28,.36,.18);
	if(slot==7) tint = vec3(.22,.34,.40);
	float rough = clamp(orm.g,.70,.90);
	float metallic = 0.;
	float relief = .94;
	if(kind==1){
		rough = clamp(orm.g,.85,.98);
		relief = .68;
	} else if(kind==2 || kind==6){
		// Grey fired tile. The river glaze and the guild slate have
		// different responses at the same physical tile size.
		tint = kind==2 ? vec3(.45,.71,.69) : vec3(.41,.49,.62);
		rough = kind==2 ? clamp(orm.g*.52,.22,.51) : clamp(orm.g,.64,.87);
	} else if(kind==3){
		tint = vec3(2.4,.47,.21);
		rough = clamp(orm.g*.53,.26,.56);
		relief = .56;
	} else if(cell==2){
		float bare = 1.-smoothstep(.025,.17,diffuse.r-diffuse.b);
		float exposure = slot==4 ? .83 : (slot==2 ? .57 : 0.);
		metallic = max(orm.b,exposure*bare);
		if(kind==5) tint *= vec3(1.45,1.13,.94);
		if(kind==7) tint *= vec3(.49,.54,.61);
		if(slot==5 || slot==7) metallic *= .17;
		rough = mix(clamp(orm.g,.36,.84),max(.31,orm.g*.56),metallic);
		relief = .62;
	}
	// Salt follows the photographed grain at the splash line. Restrict it
	// to porous northern plinths, away from elevated and snow surfaces.
	if (district==0 && (slot==0 || slot==1 || slot==3)) {
		float salt = 1.-smoothstep(.06,.48,grade+.32*(orm.r+orm.g-1.57));
		tint = mix(tint,vec3(1.15,1.11,1.04),salt);
		diffuse = mix(diffuse,vec3(.32,.297,.253),salt*.39);
		rough = mix(rough,.89,salt);
		tint *= .73+.27*smoothstep(-.085,.115,grade);
	}
	ALBEDO = min(diffuse*tint,vec3(.85))*mix(.66,1.,cavity);
	NORMAL_MAP = normal_tex;
	NORMAL_MAP_DEPTH = (1.-fade)*relief;
	ROUGHNESS = rough;
	METALLIC = metallic;
	AO = orm.r*cavity;
#ifdef TICKET_HALL
	if (slot==6) {
		vec2 cell_id = vec2(mod(hall_coord.z,4.),floor(hall_coord.z*.25));
		vec2 oblique = -vec2(dot(VIEW,TANGENT),dot(VIEW,BINORMAL))/max(.24,dot(VIEW,NORMAL));
		vec2 recess = hall_coord.xy + oblique*vec2(.249,-.176);
		vec2 gap = min(recess,1.-recess);
		float open = smoothstep(-.021,.06,min(gap.x,gap.y));
		float level = clamp(log2(max(1.,length(dx+dy)*float(textureSize(hall_rooms,0).x)*.18)),0.,3.);
		vec2 address = (cell_id+clamp(recess,.021,.979))*.25;
		float far_mix = smoothstep(23.,62.,length(VERTEX));
		float inside = .45;
		if(far_mix<1.) inside = mix(textureLod(hall_rooms,address,level).r*open,.45,far_mix);
		float warm = smoothstep(.18,.64,fract(hall_coord.z*.614+.58));
		float grazing = pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),4.);
		vec3 lamp = mix(vec3(.215,.34,.41),vec3(1.,.531,.221),warm);
		ALBEDO = vec3(.026,.054,.064)*(.58+inside);
		EMISSION = lamp*(hall_night ? .12+.55*warm : .11)*inside*(1.-grazing);
		NORMAL_MAP = vec3(.5,.5,1.);
		NORMAL_MAP_DEPTH = 0.;
		SPECULAR = .53;
		METALLIC = 0.;
		ROUGHNESS = .097+.029*warm;
		AO = 1.;
	}
#endif
}
