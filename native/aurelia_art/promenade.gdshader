shader_type spatial;
#include "res://native/environment/conditions.gdshaderinc"
// One opaque, visit-local surface for the promenade kit. Real retained rain
// film, not a second reflected viewport or a pre-rendered background.
uniform sampler2D stone_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tile_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tile_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D tile_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D oak_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D oak_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D oak_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying flat float material_kind;
varying vec3 plan;
varying vec2 metric_uv;
float cell_noise(vec2 p) {
	return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);
}
float grit(vec2 p) {
	vec2 k=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(cell_noise(k),cell_noise(k+vec2(1,0)),f.x),
		mix(cell_noise(k+vec2(0,1)),cell_noise(k+vec2(1,1)),f.x),f.y);
}
void vertex() {
	material_kind=UV.x;
	plan=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	TANGENT=abs(NORMAL.y)>.7?vec3(1,0,0):normalize(cross(vec3(0,1,0),NORMAL));
	BINORMAL=normalize(cross(NORMAL,TANGENT));
	// Metric UV axes exactly follow the generated tangent frame so the
	// repository's OpenGL (+Y) normal maps need no ad-hoc inversion.
	metric_uv=vec2(dot(plan,normalize(mat3(MODEL_MATRIX)*TANGENT)),dot(plan,normalize(mat3(MODEL_MATRIX)*BINORMAL)));
}
void fragment() {
	vec3 pigment=pow(COLOR.rgb,vec3(2.2));
	vec3 base=pigment;
	ALBEDO=base;
	ROUGHNESS=.78;
	SPECULAR=.31;
	if(material_kind==11. || material_kind==12.){
		// Landward cut ashlar dissolves into broken intertidal granite.
		// Height is in the original Aurelia chart, mean water at -0.68 m.
		float slab=float(material_kind==11.);
		vec2 q=metric_uv;
		vec2 uv=q*.47;
		vec3 stone=texture(stone_diff,uv).rgb;
		vec3 orm=texture(stone_arm,uv).rgb;
		float shore=6950.-plan.x;
		float cut=slab*(1.-smoothstep(5.5,12.,shore+stone.g*2.5));
		vec2 bond=vec2(plan.z*.598,shore*.96);
		bond.x+=.5*mod(floor(bond.y),2.);
		vec2 gap=abs(fract(bond+.5)-.5);
		float footprint=clamp(length(fwidth(bond)),.001,.19);
		float joint=cut*(1.-smoothstep(.006,.024+footprint,min(gap.x,gap.y)))*(.03/(.03+footprint));
		float spray=grit(plan.xz*vec2(.18,.33))-.5;
		float tide=-plan.y+.16*spray+.10*(stone.g-.24);
		float wash=smoothstep(.085,.64,tide);
		float brine=1.-smoothstep(.012,.079,abs(tide-.425));
		float run=grit(vec2(plan.z*.48,shore*.136))+stone.g*.47;
		float rivulet=smoothstep(.61,.91,run);
		float damp=clamp(.36+.48*wash+.18*spray+.44*world_film.y+.12*joint+.25*rivulet,0.,1.);
		vec3 rock=mix(stone,texture(tile_diff,uv*.91).rgb,cut*.79);
		rock*=mix(vec3(.58,.70,.77),.42+1.38*pigment,slab*.24);
		rock=mix(rock,vec3(dot(rock,vec3(.21,.72,.07)))*vec3(.66,.81,.84),.63);
		rock*=mix(vec3(1.),vec3(.28,.41,.39),damp);
		ALBEDO=rock*(1.-.51*joint)+vec3(.065,.055,.043)*brine*orm.r;
		ROUGHNESS=mix(.66+.24*orm.g,.22+.29*orm.g,damp);
		AO=orm.r*(1.-.31*joint);
		NORMAL_MAP=mix(texture(stone_nor_gl,uv).rgb,texture(tile_nor_gl,uv*.91).rgb,cut*.79);
		NORMAL_MAP_DEPTH=mix(1.08,.72,damp);
	} else if (material_kind==0. || material_kind==9.) {
		bool paving=material_kind==9.;
		vec2 q=metric_uv;
		vec2 uv=q*(paving?.53:.79);
		vec3 stone=paving?texture(tile_diff,uv).rgb:texture(stone_diff,uv).rgb;
		vec3 arm=paving?texture(tile_arm,uv).rgb:texture(stone_arm,uv).rgb;
		float shelter=0.;
		// The three canopies sit over their existing tables, on the east
		// side of the west walkway. The open stone remains damp after rain.
		for (int j=0;j<3;j++) {
			float z= j==0?263.: (j==1?339.:371.);
			shelter=max(shelter,1.-smoothstep(1.15,1.82,length(plan.xz-vec2(6958.23,z))));
		}
		float film=world_film.y*(paving?(1.-.82*shelter):.18);
		// Wetness remains the actual retained climate film. Only its low
		// points become mirror-like; broad raised stone stays matte.
		float puddle=smoothstep(.62,.85,.57*grit(q*.58)+.43*grit(q*1.7)+.12*film);
		float wet=clamp(film*(.20+.80*puddle),.0,1.);
		vec2 tile=q/vec2(.72,.47);
		tile.x+=.5*mod(floor(tile.y),2.);
		vec2 margin=min(fract(tile),1.-fract(tile));
		float grout=float(paving)*(1.-smoothstep(.009,.034,min(margin.x,margin.y)));
		float bevel=float(paving)*(1.-smoothstep(.037,.065,min(margin.x,margin.y)))*(1.-grout);
		float block_tone=paving?(.89+.21*cell_noise(floor(tile))):1.;
		wet*=1.-.69*grout;
		base=mix(stone,stone*pigment*2.15,.54)*block_tone;
		ALBEDO=base*mix(.94,.57,wet)*(1.-.28*grout+.05*bevel);
		ROUGHNESS=max(mix(clamp(.64+.22*arm.g,.67,.88),.155,wet),.78*grout);
		AO=mix(.91,arm.r,.65)*(1.-.20*grout);
		SPECULAR=mix(.27,.50,wet);
		NORMAL_MAP=paving?texture(tile_nor_gl,uv).rgb:texture(stone_nor_gl,uv).rgb;
		NORMAL_MAP_DEPTH=mix(.73,.34,wet);
	} else if(material_kind==1.) {
		METALLIC=.72;
		ROUGHNESS=.41;
		ALBEDO=base*(.78+.24*grit(plan.xz*46.));
	} else if(material_kind==2.) {
		// Blind storefront glazing belongs to genuinely solid street walls;
		// use a dark reflective facing, not a fictional traversable room.
		ROUGHNESS=.24;
		METALLIC=.14;
		SPECULAR=.47;
		ALBEDO=mix(base,vec3(.035,.065,.079),.27);
	} else if(material_kind==3.) {
		EMISSION=base*.72;
		ROUGHNESS=.64;
	} else if(material_kind==10.) {
		vec2 weave=sin(plan.xz*180.);
		ALBEDO=base*(.86+.10*grit(plan.xz*9.)+.04*weave.x*weave.y);
		ROUGHNESS=.91;
	} else if(material_kind==8.) {
		// Dark Wood, 2 m. Translate each plank in the grain direction.
		vec2 st=metric_uv*.5;
		vec2 dx=dFdx(st),dy=dFdy(st);
		if(plan.x<6950.){
			float course=floor((6950.-plan.x)/.28);
			st.y+=fract(course*.618)*.84;
		}
		vec3 oak=textureGrad(oak_diff,st,dx,dy).rgb;
		vec3 orm=textureGrad(oak_arm,st,dx,dy).rgb;
		float spray=1.-smoothstep(-.55,.03,plan.y);
		float rim=smoothstep(1.06,1.68,abs(plan.z-304.5));
		float deck=(1.-step(6950.,plan.x))*(1.-smoothstep(1.69,1.75,abs(plan.z-304.5)));
		float wet=clamp(.73*world_film.y+.58*spray+deck*(.23+.34*rim+.21*orm.g),0.,1.);
		ALBEDO=mix(oak,base*(.62+2.4*oak.r),.52)*(1.-wet*.27);
		NORMAL_MAP=textureGrad(oak_nor_gl,st,dx,dy).rgb;
		NORMAL_MAP_DEPTH=.86*(1.-smoothstep(34.,78.,length(VERTEX)));
		AO=orm.r;
		ROUGHNESS=mix(clamp(orm.g,.64,.91),.34+.24*orm.g,wet);
	} else {
		ROUGHNESS=.59;
		ALBEDO=base*(.88+.15*grit(plan.xz*38.));
	}
}
