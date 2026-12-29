shader_type spatial;
#include "res://native/xinhai_surfaces/weather.gdshaderinc"
#include "res://native/xinhai_surfaces/ripples.gdshaderinc"
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D soil_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D soil_r : repeat_enable, filter_linear_mipmap;
// One opaque finish for the garden joinery. UV.x follows ArchitectureMesh.
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D wood_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D wood_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D stone_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D filigree : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool night;
#include "res://native/vegetation/wind.gdshaderinc"
uniform bool flexible = false;
uniform bool wet;
uniform bool ultra;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
varying vec3 p;
varying vec2 uv_m;
varying flat float kind;
varying flat vec3 dye;
#include "res://native/vegetation/cloth.gdshaderinc"
void vertex(){
	p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz - vec3(12000.,0.,-300.);
	kind = UV.x;
	if (flexible) {
		float load = smoothstep(.035,3.25,VERTEX.y);
		VERTEX = bend_species(VERTEX,MODEL_MATRIX,.31*load,.18*smoothstep(.02,1.38,VERTEX.y),BAMBOO_RESPONSE);
	}
	if (kind==13.) VERTEX.y += .104*swell(p.xz*2.4,TIME*.67).x;
	dye = COLOR.rgb*COLOR.rgb;
	vec3 axis = abs(NORMAL.y)>.9 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(axis,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	uv_m = vec2(dot(VERTEX,TANGENT),dot(VERTEX,BINORMAL));
	if (kind==10. && UV.y<0.) VERTEX += lift_fabric(VERTEX,MODEL_MATRIX,TIME,-UV.y);
}
float footprint(vec2 v, vec2 half_extent){
	vec2 edge = abs(v)-half_extent;
	return length(max(edge,vec2(0.)))+min(max(edge.x,edge.y),0.);
}
void fragment(){
	vec3 c = dye;
	vec3 n = vec3(.5,.5,1.);
	float dark = 1.;
	float rough = .68;
	float metal = 0.;
	vec3 glow = vec3(0.);
	float closeup = 1.-smoothstep(22.,57.,length(VERTEX));
	vec3 wn = mat3(INV_VIEW_MATRIX)*NORMAL;
	float z = abs(p.z);
	float x = p.x+20.;

	float exposed = p.y>5.3 ? 1. : xh_garden_exposure(p.xz);
	float damp = world_film.y*clamp(.14+.79*max(0.,wn.y)+max(.0,dot(-wn.xz,world_wind))*.03,.0,1.)*exposed;
	float film = 0.;
	bool floor_tile = kind==12.;
	bool pool = kind==13.;
	if (kind==0. || floor_tile){
		vec2 st = uv_m*.5;
		vec3 scan = texture(stone,st).rgb;
		vec2 arm = texture(stone_arm,st).rg;
		n = texture(stone_n,st).rgb;
		c *= .37+1.82*scan;
		rough = clamp(arm.g,.55,.94);
		dark = arm.r;
		float bed = min(footprint(vec2(x-6.*clamp(round(x/6.),-2.,2.),z-7.),vec2(2.42,1.74)),
			footprint(vec2(p.x-32.,z-6.),vec2(7.03,2.04)));
		float foot = min(bed,min(footprint(vec2(x,p.z+1.3),vec2(1.25,.21)),
			footprint(vec2(p.x-24.,p.z+1.35),vec2(1.06,.41))));
		float joint = 1.-smoothstep(.01,.43,foot);
		float stain = texture(stone_arm,p.xz*.114+uv_m*.23).g;
		float moss = smoothstep(.59,.94,stain+.62*(1.-arm.r))*(floor_tile ? joint : 1.-smoothstep(.05,.61,p.y));
		c = mix(c,vec3(.058,.12,.031),moss*.85);
		dark *= 1.-.39*joint;
		if (floor_tile){
			if (world_film.y>.001){
				vec2 sat = xh_wetness(p.xz-vec2(0.,300.),.086*joint,exposed,1.-arm.r,world_film.y);
				damp = sat.x;
				film = sat.y;
			}
			float line = abs(z-(p.x>15. ? 3.21 : 3.84));
			float aa = clamp(fwidth(z),.007,.17);
			float border = 1.-smoothstep(.21,.21+aa,line);
			float wire = 1.-smoothstep(.014,.014+aa,abs(line-.18));
			c = mix(c,vec3(.031,.079,.074)*(.55+scan),border);
			c = mix(c,vec3(.48,.28,.11),wire);
			c *= 1.-.18*smoothstep(4.,5.,z);
			// Occlusion under the east/west beams and the four lantern houses.
			float roof = min(footprint(vec2(x,z),vec2(6.6,6.9)),footprint(vec2(abs(x)-12.,z-7.),vec2(2.9,2.3)));
			dark *= .56+.44*smoothstep(-.8,1.4,roof);
		}
		c *= mix(.71,1.,dark);
	} else if (kind==7.){
		bool vertical = abs(wn.y)<.24;
		vec2 st = (vertical ? uv_m.yx : uv_m)*vec2(.49,.85);
		// Independent saw starts on the eight short timber crossings.
		// Use one offset for colour, normal and ORM, constant within each board.
		if (!vertical && p.y<.0 && abs(abs(p.z)-7.)<1.9 && abs(p.x+20.)<9.5) {
			float board = round((abs(p.z)-7.)/.252);
			st.x += fract(board*.618+round((p.x+29.)/6.)*.37);
		}
		vec3 grain = texture(wood,st).rgb;
		vec2 arm = texture(wood_arm,st).rg;
		n = texture(wood_n,st).rgb;
		if (vertical) n.xy = n.yx;
		dark = arm.r;
		c = mix(c,c*(.32+grain*3.8)+.18*grain,closeup);
		c *= .77+.28*arm.r;
		float lacquer = smoothstep(.026,.164,c.r-c.g);
		rough = mix(.37+.47*arm.g,.152+.15*arm.g,lacquer);
	} else if (kind==15.) {
		vec2 st = p.xz/3.15;
		c = texture(soil,st).rgb*.56;
		n = texture(soil_n,st).rgb;
		rough = .49+.34*texture(soil_r,st).r;
		dark = .79;
	} else if (kind==8.) {
		float chase = texture(filigree,uv_m*.59).r;
		c = mix(c*.54,vec3(.69,.39,.115),smoothstep(.28,.69,chase));
		rough = .54-.29*chase;
		metal = .49;
	} else if (kind==9.) {
		// Rounded glazed rolls follow the downhill axis of each roof facet.
		vec2 st = abs(wn.x)>abs(wn.z) ? p.zx : p.xz;
		float rib = st.x*4.72;
		float fade = 1.-smoothstep(.11,.51,fwidth(rib));
		float flute = cos(6.28318*rib);
		float joint = smoothstep(.88,.99,fract(st.y*2.85));
		c *= 1.28+fade*(.29*flute-.42*joint);
		n.x += .29*fade*sin(6.28318*rib);
		vec2 glaze = texture(stone_arm,st*.56).rg;
		n.xy += .19*(texture(stone_n,st*.56).xy-.5);
		c *= .78+.25*glaze.r;
		rough = .179+.168*glaze.g+.14*joint*fade-.069*damp;
	} else if (kind==3.) {
		glow = c*(night ? 2.13 : .64);
	} else if (kind==1.) {
		vec2 patina = texture(wood_arm,uv_m*2.).rg;
		metal = .84*patina.r;
		rough = .174+.29*patina.g;
	} else if (kind==14.) {
		// Backlit thin leaves and petals keep some colour inside a shaded pool.
		glow = c*(night ? .16 : .31);
		rough = .52;
	} else if (pool) {
		float pixel = length(fwidth(p.xz));
		vec2 slope = capillaries(p.xz*1.7,TIME*.81,pixel*1.7,ultra);
		if (world_film.x>.001 && pixel<.087) slope += impact(p.xz*3.2,TIME*2.1)*.11*exposed*world_film.x;
		n.xy += vec2(-slope.x,slope.y)*.68;
		float depth = texture(stone,p.xz*.35+slope*.14).g;
		c = mix(vec3(.015,.061,.054),vec3(.063,.178,.127),depth);
		SPECULAR = .32;
		float fringe = abs(mod(p.x+23.,6.)-3.);
		float ledge = min(1.67-abs(z-7.),2.4-fringe);
		if (p.x>15.) ledge = min(1.96-abs(z-6.),6.96-abs(p.x-32.));
		dark = .44+.56*smoothstep(.03,.34,ledge);
		c *= dark;
		rough = .091+.055*world_film.x;
	}
	// Opaque pools receive the renderer's sky and reflection probes.
	if (kind!=3. && !pool){
		c *= 1.-.25*damp;
		if (floor_tile) {
			rough = mix(mix(rough,.44,damp),.082,film);
			n.xy = mix(n.xy,vec2(.5),.76*film);
		} else {
			rough *= 1.-.21*damp;
		}
		if (night) glow += c*vec3(.105,.081,.061);
	}
	ALBEDO = c;
	EMISSION = glow;
	AO = dark;
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = closeup*(pool ? 1. : .65);
}
