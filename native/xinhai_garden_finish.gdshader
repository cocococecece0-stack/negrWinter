shader_type spatial;
// One opaque finish for the garden joinery. UV.x follows ArchitectureMesh.
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D wood_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D wood_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D stone_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D filigree : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool night;
uniform bool wet;
uniform bool ultra;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
varying vec3 p;
varying vec2 uv_m;
varying flat float kind;
varying flat vec3 dye;
void vertex(){
	p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz - vec3(12000.,0.,-300.);
	kind = UV.x;
	dye = COLOR.rgb*COLOR.rgb;
	vec3 axis = abs(NORMAL.y)>.9 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(axis,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	uv_m = vec2(dot(VERTEX,TANGENT),dot(VERTEX,BINORMAL));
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
	bool shelter = abs(x)<6.93 && z<7.17 && p.y<5.3;
	float damp = wet && !shelter ? .29+.71*max(0.,wn.y) : 0.;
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
		vec2 st = uv_m*vec2(.48,.61);
		vec3 grain = texture(wood,st).rgb;
		vec2 arm = texture(wood_arm,st).rg;
		n = texture(wood_n,st).rgb;
		dark = arm.r;
		c = mix(c,c*(.32+grain*3.8)+.18*grain,closeup);
		c *= .77+.28*arm.r;
		rough = .29+.47*arm.g;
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
		rough = .31-.14*damp;
	} else if (kind==3.) {
		glow = c*(night ? 2.13 : .64);
	} else if (kind==1.) {
		metal = .62;
		rough = .33;
	} else if (kind==14.) {
		// Backlit thin leaves and petals keep some colour inside a shaded pool.
		glow = c*(night ? .16 : .31);
		rough = .52;
	} else if (pool) {
		vec2 waves = texture(stone_n,p.xz*.24+TIME*vec2(.018,.011)).rg-.5;
		if (ultra) waves += texture(stone_n,p.zx*.57-TIME*.012).rg-.5;
		n.xy += waves*(wet ? .34 : .14);
		float depth = texture(stone,p.xz*.35+waves*.14).g;
		c = mix(vec3(.019,.082,.067),vec3(.076,.244,.167),depth);
		float fringe = abs(mod(p.x+23.,6.)-3.);
		float ledge = min(1.67-abs(z-7.),2.4-fringe);
		if (p.x>15.) ledge = min(1.96-abs(z-6.),6.96-abs(p.x-32.));
		dark = .44+.56*smoothstep(.03,.34,ledge);
		c *= dark;
		rough = .21;
	}
	if ((floor_tile && damp>.1) || pool || kind==9.){
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		ray.xz += (n.xy-.5)*(pool ? .68 : .24);
		vec3 sky = mix(horizon,zenith,smoothstep(.01,.71,ray.y));
		vec2 hit = p.xz+ray.xz*(5.1-p.y)/max(.075,ray.y);
		float cover = footprint(hit+vec2(20.,0.),vec2(7.3,7.5));
		float kiosk = footprint(abs(hit+vec2(20.,0.))-vec2(12.,7.),vec2(3.12,2.51));
		float occlusion = smoothstep(-.66,.66,min(cover,kiosk));
		if (kind!=9.){
			sky = mix(vec3(.075,.039,.016),sky,occlusion);
			vec2 lamp = abs(p.xz+vec2(20.,0.)+ray.xz*(3.15-p.y)/max(.075,ray.y));
			float glint = length(vec2(abs(lamp.x-6.),lamp.y-4.38));
			sky += vec3(1.,.37,.085)*(night ? 3. : 1.1)*(1.-smoothstep(.08,.63,glint));
		}
		float grazing = pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.);
		glow += sky*dark*(.09+.79*grazing)*(pool ? .31 : (kind==9. ? .29 : .37*damp));
	}
	if (kind!=3. && !pool){
		c *= 1.-.25*damp;
		rough = mix(rough,.23,.74*damp);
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
