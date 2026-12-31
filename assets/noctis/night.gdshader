shader_type spatial;
// Noctis local metres. The three paths share one finish table:
// architecture UV, structural box custom data, authored GLB UV2 + baked AO.
#include "res://native/living/volume.gdshaderinc"
uniform sampler2D wall_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D court_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D court_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D court_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D oak_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D oak_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D oak_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D trim_diff : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D trim_nor_gl : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D trim_arm : filter_linear_mipmap, repeat_disable;

varying vec3 site;
varying flat float kind;
varying vec3 dye;
varying float cavity;
varying float wear;
varying flat float fitted;
varying flat float charted;
#include "res://assets/noctis/flux.gdshaderinc"
uniform vec4 spill[6];

#include "res://native/vegetation/cloth.gdshaderinc"
#include "res://native/environment/retention.gdshaderinc"
void vertex() {
	site = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz-vec3(16000.,0.,0.);
	fitted = step(31.5,UV2.x);
	kind = fitted>0.5 ? round(UV2.x)-32. : (INSTANCE_CUSTOM.b>0.5 ? round(INSTANCE_CUSTOM.r*16.) : round(UV.x));
	charted = fitted<.5 && INSTANCE_CUSTOM.b<=.5 && UV.x-kind>.125 ? 1. : 0.;
	dye = fitted>.5 ? sqrt(max(COLOR.rgb,vec3(0.))) : COLOR.rgb;
	if (kind==15.) {
		float lift = smoothstep(.92,1.55,VERTEX.y);
		VERTEX.x += lift*.056*sin(6.3*TIME+site.x*4.1+site.z);
		VERTEX.y += lift*.088*sin(8.1*TIME+site.z*3.3);
	}
	if (charted<.5 && fitted<.5 && INSTANCE_CUSTOM.b<=.5 && UV.y<-.001) {
		if (UV.y< -1.5) {
			// Two plaques per guild. In square coordinates the support axis
			// sits at y=3.57+1.75 and z=79-1.5. Keep the iron crest rigid.
			vec2 hinge = vec2(5.32,77.5);
			float phase = TIME*2.38+sign(VERTEX.x)+dot(MODEL_MATRIX[3].xz,vec2(.34,.41));
			float angle = -dot(world_wind,MODEL_MATRIX[2].xz)*(.004+.0026*sin(phase));
			float s = sin(angle);
			float c = cos(angle);
			mat2 turn = mat2(vec2(c,s),vec2(-s,c));
			VERTEX.yz = hinge+turn*(VERTEX.yz-hinge);
			NORMAL.yz = turn*NORMAL.yz;
		} else if (kind==10.) {
			VERTEX += lift_fabric(VERTEX,MODEL_MATRIX,TIME,-UV.y);
		}
	}
	cavity = fitted>0.5 ? COLOR.a : 1.;
	wear = fitted>0.5 ? UV2.y : 0.;
}

// Tile borders contain wrapped samples. The derivative precedes the wrap.
vec2 footprint(vec2 slope) {
	return slope*min(.484375,.007/max(.00001,length(slope)));
}
#define PLATE(tex,t,cell) textureGrad(tex,cell+0.0078125+0.484375*fract(t),footprint(dFdx(t)),footprint(dFdy(t))).rgb

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 a = abs(n);
	bool horizontal = a.y>max(a.x,a.z);
	vec3 u = horizontal ? vec3(sign(n.y),0.,0.) : (a.x>a.z ? vec3(0.,0.,-sign(n.x)) : vec3(sign(n.z),0.,0.));
	if (charted>.5 && kind==11.) u = cross(n,vec3(0.,1.,0.));
	u = normalize(u-n*dot(u,n));
	vec3 v = cross(n,u);
	vec2 p = vec2(dot(site,u),-dot(site,v));
	if (charted>.5) p = vec2((UV.x-kind-.25)*128.,kind==11. ? UV.y : -UV.y);
	float near = 1.-smoothstep(13.,37.,length(VERTEX));
	vec3 base;
	vec3 orm;
	vec3 bump;
	float relief = .82;
	float damp = 0.;
	vec3 glow = vec3(0.);
	float polish = clamp(wear,0.,1.);
	if (kind==15.) {
		base = dye*dye;
		bump = vec3(.5,.5,1.);
		orm = vec3(1.,.96,0.);
		glow = base*(2.4+.31*sin(TIME*7.+site.x*4.));
	} else if (kind==7. || kind==8.) {
		vec2 q = fitted>0.5 ? UV : p*0.5;
		base = texture(oak_diffuse,q).rgb*(0.45+1.6*dye);
		orm = texture(oak_arm,q).rgb;
		orm.g = clamp(orm.g-.13*polish,.32,.68);
		orm.b = 0.;
		bump = texture(oak_nor_gl,q).rgb;
	} else if (kind==1. || kind==10. || kind==11. || kind==3. || kind==2. || kind==12.) {
		bool cloth = kind==10.;
		bool roof = kind==11.;
		vec2 cell = roof ? vec2(0.) : (cloth ? vec2(0.,.5) : vec2(.5,0.));
		vec2 q = fitted>0.5 ? UV : p/(roof ? 3. : (cloth ? .271 : 2.));
		base = PLATE(trim_diff,q,cell);
		orm = PLATE(trim_arm,q,cell);
		bump = PLATE(trim_nor_gl,q,cell);
		if (roof) {
			base *= vec3(.41,.49,.62);
			orm = vec3(orm.r,clamp(orm.g,.55,.85),0.);
		} else if (cloth) {
			base = (base+.085)*dye*dye*1.67;
			orm = vec3(orm.r,clamp(orm.g,.85,.95),0.);
		} else if (kind==3. || kind==2. || kind==12.) {
			// Backed leaded glass and soot darkened lantern panes.
			float grime = smoothstep(.48,.9,orm.g)*(.17+.6*(1.-cavity));
			float seeded = clamp(.57+base.r*1.6+.31*orm.r,.62,1.26);
			base = dye*dye*(.37+.3*base.r);
			orm = vec3(orm.r,.23+grime*.45,.0);
			relief = .12;
			float centre = clamp(dot(NORMAL,VIEW),0.,1.);
			glow = dye*dye*(kind==12. ? 4.3 : 1.05)*(.69+.31*centre)*(1.-grime)*cavity*seeded;
			if (charted>.5) {
				// A timber workshop behind each paired lancet. No modern rooms.
				if (kind==3. && near>.001) {
					vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
					vec2 ray = vec2(-dot(eye,u),dot(eye,v))*vec2(1.1,.62)/max(.14,centre);
					vec2 entry = clamp(vec2(.5+p.x*.71,.87+p.y*.15),vec2(.06),vec2(.94));
					vec2 inv = inverse_ray(ray);
					vec4 hit = room_exit(entry,ray,inv);
					vec2 oak = hit.w==1. ? hit.zy : (hit.w==2. ? hit.xz : hit.xy);
					vec3 timber = textureLod(oak_diffuse,oak*1.63,2.).rgb;
					float beam = smoothstep(.024,.051,abs(fract(oak.x*3.)-.5));
					float shelf = furniture(entry,inv,floor(fract(dye.r*19.)*8.),hit.z);
					glow *= mix(vec3(1.),(.48+timber*2.4)*(.47+.53*beam)*shelf*(hit.w==0. ? 1. : .62),near);
				}
				float rim = smoothstep(.12,.5,abs((UV.x-kind-.25)*128.));
				float sill = 1.-smoothstep(.01,.24,UV.y);
				glow *= (1.-.32*max(rim,sill))*(.81+.19*orm.r);
			}
			if (kind==12.) {
				float soot = smoothstep(.68,1.,abs(UV.y*2.-1.));
				glow *= (1.-.56*soot)*(.84+.14*base.r);
				// Roll off hot panes without clipping the amber hue.
				glow /= 1.+.091*max(glow.r,max(glow.g,glow.b));
				if (abs(site.z-65.)<.6 || (site.z>81. && site.z<97. && site.y>5.9 && site.y<7.6)) {
					int ward = clamp(int(round(site.x/100.)),0,2);
					if ((guilds & (1<<ward))==0) glow *= .18;
				}
			}
		} else {
			float oxide = smoothstep(.53,.89,orm.g)*(1.-polish);
			base = mix(dye*dye*(.37+.85*base),vec3(.101,.076,.048),oxide*.49);
			// Exterior clock case and spire ferrules retain verdigris in
			// sheltered pits. The illuminated hour pins have a different ID.
			float old_brass = smoothstep(.11,.33,dye.r-dye.b)*smoothstep(7.9,10.3,site.y);
			float tarnish = old_brass*smoothstep(.36,.96,oxide+.39*(1.-orm.r));
			base = mix(base,vec3(.034,.069,.057),.68*tarnish);
			orm = vec3(orm.r,clamp(.28+orm.g*.36-.17*polish+.1*tarnish,.25,.74),.94-.28*oxide-.32*tarnish);
		}
	} else if (kind>=13. && n.y>.72) {
		vec2 q = p/(kind==13. ? 2. : 1.8);
		if (kind==13.) {
			base = texture(court_diff,q).rgb;
			orm = texture(court_arm,q).rgb;
			bump = texture(court_nor_gl,q).rgb;
		} else {
			base = texture(paving_diff,q).rgb;
			orm = texture(paving_arm,q).rgb;
			bump = texture(paving_nor_gl,q).rgb;
		}
		vec2 lot = vec2(mod(site.x+50.,100.)-50.,site.z);
		float aisle = max(abs(lot.x)-11.42,abs(lot.y-89.)-8.7);
		float edge = 1.-smoothstep(.0,1.25,abs(aisle));
		float contact = max(edge,1.-smoothstep(0.,.48,max(abs(lot.x)-2.,abs(lot.y-90.)-.67)));
		if (lot.y>60. && site.y<1.) {
			vec2 stalls = vec2(abs(abs(lot.x)-19.),abs(mod(lot.y-74.,8.)-4.));
			float bench = max(stalls.x-2.,stalls.y-2.9);
			if (lot.y>74. && lot.y<98.) contact=max(contact,1.-smoothstep(0.,.56,bench));
		}
		// Low frequency drainage follows a second, oblique sample of
		// photographed mortar relief. The local AO pits fill first.
		vec2 macro = mat2(vec2(.082,.051),vec2(-.051,.082))*p;
		vec3 field = texture(wall_arm,macro).rgb;
		float joint = 1.-orm.r;
		float water = (1.-field.r)*.92+field.g*.55+joint*.5+edge*.13;
		float reserve = noctis_rain(site);
		damp = smoothstep(.812-.145*reserve,1.05-.073*reserve,water)*(.27+.73*reserve)*(aisle<0. ? .15 : 1.);
		float level = smoothstep(.88,.994,n.y);
		float pool = smoothstep(1.01,1.18,water)*damp*level;
		// Small channels follow photographed mortar cavities and decline.
		// Keep the cold retained film after the rain-driven motion stops.
		float seam = smoothstep(.13,.51,joint)*reserve*near;
		float rivulet = seam*world_film.x;
		if (seam>.01) {
			float down = dot(site.xz,n.xz+vec2(.13,.27));
			float roll = sin(TIME*4.8-down*27.+field.g*6.);
			bump.xy += vec2(.037,.062)*roll*rivulet;
			damp = max(damp,seam*.72);
			pool = max(pool,seam*level*smoothstep(.55,.91,reserve)*.76);
		}
		base = mix(base,vec3(dot(base,vec3(.3,.58,.12))),.68)*vec3(.78,.79,.81);
		base *= (1.-.36*damp)*(1.-.52*contact);
		orm.r *= 1.-.5*contact;
		orm.g = mix(clamp(orm.g,.70,.90),.46,damp);
		orm.g = mix(orm.g,.086,pool);
		orm.b = 0.;
		relief = mix(.84,.06,pool)*mix(1.,.54,damp);
		if (near>.01) {
			bump.xy += (texture(wall_nor_gl,p*1.37).xy-.5)*.22*near;
		}
		// Retained dirty ice / slush collects at the market kerb and pier
		// bases only. The centre aisle stays wet, not a white snow carpet.
		// Reuse the existing stone ARM field, climate wetness and normal.
		if (kind==13. && lot.y>60. && lot.y<99. && abs(lot.x)>11.45 && site.y<.5) {
			float bank = max(1.-smoothstep(.0,1.7,abs(abs(lot.x)-27.15)),
				(1.-smoothstep(.0,.76,abs(abs(lot.x)-12.65)))*smoothstep(73.,77.,lot.y));
			float broken = smoothstep(.40,.62,field.g+field.r*.22);
			float slush = bank*broken*(.72-.26*reserve);
			base = mix(base,vec3(.40,.42,.43)*(1.-.18*reserve),slush);
			orm.g = mix(orm.g,.72,slush);
			relief = mix(relief,.30,slush);
			damp *= 1.-slush*.56;
		}
		// A finite vertical light reflected in a disturbed wet plane.
		// Angular widths grow with roughness, no screen or reflection atlas.
		if (damp>.045 && near>.01) {
			vec3 ray = reflect(mat3(INV_VIEW_MATRIX)*(-VIEW),normalize(n+vec3(bump.x-.5,0.,.5-bump.y)*relief*.6));
			for(int j=0;j<6;j++) {
				vec3 l = spill[j].xyz-site;
				float d = max(1.,dot(l,l));
				vec3 dir = l*inversesqrt(d);
				float lateral = dot(ray.xz,vec2(dir.z,-dir.x));
				float e = max(0.,1.-dot(ray,dir));
				float focus = mix(.81,1.41,pool);
				float shape = focus/(1.+(e*53.+lateral*lateral*350.)*focus);
				glow += vec3(1.,.415,.133)*damp*near*spill[j].w*shape*shape*21./(1.+.18*d);
			}
		}
	} else {
		// Continuous courses. Vary exposure with the existing patina plate.
		vec2 q = p/2.5;
		base = texture(wall_diff,q).rgb;
		orm = texture(wall_arm,q).rgb;
		bump = texture(wall_nor_gl,q).rgb;
		relief = .32;
		float grey = dot(base,vec3(.29,.6,.11));
		float shade = clamp(dot(dye,vec3(.3,.56,.14)),.13,.82);
		float floor_y = site.y>31.7 ? 31.9 : -.10;
		float foot = (1.-smoothstep(.02,.76,site.y-floor_y))*step(floor_y-.1,site.y);
		vec3 stain = PLATE(trim_diff,p*vec2(.127,.067),vec2(.5));
		shade *= mix(.86,1.09,smoothstep(.032,.34,stain.g));
		// Vertical seepage occupies narrow, wind-facing channels; the
		// streak inherits its width and breaks from the scanned ARM plate.
		float runoff = noctis_rain(site)*near*(1.-smoothstep(.18,.83,a.y));
		if (runoff>.01) {
			vec2 line = vec2(p.x*.86+(.5-bump.x)*.031,site.y*.038);
			float track = 1.-texture(wall_arm,line).r;
			float stream = smoothstep(.12,.48,track+(.5-orm.r)*.09)*runoff;
			shade *= 1.-.19*stream;
			bump.y += .046*stream*world_film.x*sin(site.y*16.+TIME*5.+track);
			orm.g = mix(orm.g,.36,stream);
		}
		float moss = foot*clamp((1.-orm.r)*2.4+stain.g*1.9,.05,.96);
		base = mix(vec3(.89,.875,.86)*grey,base,clamp(stain.r*2.4,.12,.62))*(.54+1.23*shade);
		base = mix(base,stain*vec3(.42,.51,.31),moss);
		orm = vec3(orm.r*(1.-.27*foot),clamp(orm.g,.70-.24*runoff,.9)-.21*moss,0.);
		if (near>.01) bump.xy += (texture(paving_nor_gl,q*3.92).xy-.5)*.13*near;
	}
	// Local cold reflected sky in the MARKET ONLY. The old court was
	// crushed to black in the rain profile; keep the relief/AO, preserve all
	// other city and day/night values, and soften the red leaded glass.
	float district_x = abs(mod(site.x+50.,100.)-50.);
	float market = smoothstep(57.,63.,site.z)*(1.-smoothstep(100.,104.,site.z))*(1.-smoothstep(27.,33.,site.y));
	float public_side = max(smoothstep(11.,12.,district_x), max(1.-smoothstep(78.,80.,site.z),smoothstep(8.,9.,site.y)));
	if (market>0.) {
		if (kind==3. || kind==12.) {
			float peak = max(glow.r,max(glow.g,glow.b));
			vec3 honey = vec3(1.,.56,.24)*peak;
			// Only masonry-market fixtures, not the seal or portal lights.
			float glass = kind==3. ? .62 : .26;
			glow = mix(glow,honey,glass*market);
		} else if (kind!=2. && kind!=15.) {
			glow += base*vec3(.17,.183,.204)*market*public_side*mix(.25,1.,orm.r)*(1.-.66*orm.b);
		}
	}
	weather_finish(kind,noctis_rain(site),n,base,orm);
	vec2 slope = (bump.xy*2.-1.)*relief*mix(.28,1.,near);
	vec3 surface = fitted>.5 ? normalize(NORMAL+TANGENT*slope.x+BINORMAL*slope.y) :
		normalize(mat3(VIEW_MATRIX)*(n+u*slope.x+v*slope.y));
	NORMAL = surface;
	ALBEDO = base;
	AO = clamp(orm.r*cavity,.05,1.);
	AO_LIGHT_AFFECT = .58;
	ROUGHNESS = clamp(orm.g,.05,.96);
	METALLIC = orm.b;
	// Include the scan AO and the local Blender bake in diffuse transfer.
	vec3 irradiance_rgb = amber_bounce(site,mat3(INV_VIEW_MATRIX)*surface);
	glow += base*irradiance_rgb*mix(.19,1.,AO)*(1.-.68*orm.b);
	EMISSION = glow;
}
