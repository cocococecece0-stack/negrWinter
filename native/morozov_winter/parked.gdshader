shader_type spatial;
// Baked car-space metres. Both the seam masks and the salt follow the
// stationary vehicle's original body curves and two axle locations.
uniform vec3 lacquer : source_color = vec3(.12,.14,.16);
uniform sampler2D town : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D deposits : filter_linear_mipmap, repeat_enable;
#include "res://native/morozov_press.gdshaderinc"
#include "res://native/morozov_facades/atlas.gdshaderinc"
uniform sampler2D metal : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pane_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pane_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pane_arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D snow_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int panel = 0;
uniform float night = 0.;
uniform float frost = .36;
varying vec3 p;
varying flat vec3 pivot;
void vertex() {
	p = VERTEX;
	pivot = MODEL_MATRIX[3].xyz;
}
void fragment() {
	float z = p.z<0. ? p.z+1.35 : p.z-1.28;
	vec2 hub = vec2(z,p.y-.42);
	float radius = length(hub);
	float close = 1.-smoothstep(8.,24.,length(VERTEX));
	vec3 relief = vec3(.5,.5,1.);
	float depth = 1.06;
	float occlusion = 1.;
	float dirt_load = .64+.31*fract(.19*pivot.z+.14*pivot.x);
	vec2 film_uv = vec2(p.z+.26*p.x,p.y+.43*p.x)+pivot.zx*.112;
	float grit = texture(deposits,film_uv*vec2(1.21,.88)).r;
	float salt = texture(deposits,film_uv*vec2(2.1,.21)).r;
	float side = smoothstep(.59,.84,abs(p.x));
	float arch = 1.-smoothstep(.034,.17,abs(radius-.477));
	float mud = clamp((1.-smoothstep(.15,.92,p.y+salt*.17))+.73*arch*side,0.,1.);
	float brine = smoothstep(.13,.66,.61*grit+.32*salt+.28*mud+.12*frost);
	mud *= dirt_load;
	vec3 city = vec3(0.);
	float grazing = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	if (panel<2) {
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		// Project against the same walls as the pavement reflections.
		vec3 world = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
		vec3 along = (vec3(10.85,12.,23.)-sign(ray)*world)/max(abs(ray),vec3(.001));
		vec3 hit = world+ray*min(along.x,min(along.y,along.z));
		ray = normalize(hit-vec3(0.,2.3,pivot.z*.32));
		vec2 uv = vec2(atan(ray.z,ray.x)*.159155+.5,.25-.159155*asin(clamp(ray.y,-.99,.99)));
		uv.y = clamp(uv.y,.037,.463)+.5*night;
		city = textureLod(town,uv,1.3+2.*brine).rgb;
		city = mix(city,vec3(dot(city,vec3(.24,.65,.11))),.62);
		city *= mix(vec3(.64,.79,.92),vec3(.28,.35,.47),night);
	}
	vec3 base = lacquer;
	float rough = .28;
	float horizontal = max(0.,(mat3(INV_VIEW_MATRIX)*NORMAL).y);
	float crust = smoothstep(.45,.92,.47*grit+.41*salt+.43*frost)*horizontal;
	float ledge = smoothstep(.48,.84,abs(p.x)) + .42*smoothstep(1.,1.84,abs(p.z));
	float metalness = .42;
	vec3 reflected = vec3(0.);
	SPECULAR = .5;
	if (panel==0) {
		float gap = min(abs(p.z-.64),abs(p.z+.855));
		// The rolled lip is clean metal at the very edge. Thrown brine
		// collects at the trailing end, with a thin dark rubber liner.
		float lip = side*(1.-smoothstep(.005,.022,abs(radius-.49)));
		float spray = smoothstep(-.24,.41,z)*(1.-smoothstep(.26,.8,p.y))*side;
		mud = max(mud,spray*salt);
		float seam = (1.-smoothstep(.004,.014+fwidth(p.z),gap))*side;
		float trim = 1.-smoothstep(.006,.021,abs(p.y-.842-.04*p.z));
		float lower = 1.-smoothstep(.002,.024,abs(p.y-.335));
		base *= 1.-.67*max(seam,side*lower);
		base = mix(base,vec3(.17,.18,.2),trim*side*.13);
		base *= 1.-.64*side*(1.-smoothstep(.44,.48,radius));
		base = mix(base,vec3(.207,.162,.119),mud*(.14+.46*brine));
		base += vec3(.23,.23,.20)*side*arch*smoothstep(.43,.67,salt+.21*grit);
		base = mix(base,lacquer*.41,lip*.53);
		float inset = 1.-smoothstep(.007,.023,abs(radius-.47));
		base *= 1.-.66*inset*side;
		float tail = smoothstep(1.76,2.13,p.z);
		float gasket = 1.-smoothstep(.002,.014,abs(p.y-.70));
		base *= 1.-.58*tail*gasket;
		vec2 coat = UV*.352;
		vec3 alloy = texture(metal,coat).rgb;
		vec3 orm = texture(metal_arm,coat).rgb;
		relief = texture(metal_n,coat).rgb;
		depth = .13+.54*mud;
		occlusion = orm.r*(1.-.52*inset*side);
		base *= .87+.46*alloy.g;
		rough = .155+.132*orm.g+.43*mud+.059*brine;
		metalness = .13+.25*orm.b;
		metalness *= 1.-.7*mud;
		reflected = city*(.085+.38*grazing)*(1.-mud);
		CLEARCOAT = .44*(1.-.89*mud);
		CLEARCOAT_ROUGHNESS = .21+.42*brine;
	} else if (panel==1) {
		float pillar = (1.-smoothstep(.036,.064,abs(p.z-.22)))*smoothstep(.52,.65,abs(p.x));
		float edge = 1.-smoothstep(.989,1.054,p.y-.034*p.z);
		float back = smoothstep(.56,.83,p.z)* (1.-smoothstep(.611,.733,abs(p.x)));
		float heater = abs(fract((p.z-.6)*21.)-.5);
		float lines = (1.-smoothstep(.014,.058,heater))*back*(1.-smoothstep(.009,.031,fwidth(p.z)));
		float seal = max(edge,pillar);
		seal = max(seal,back*smoothstep(1.32,1.47,p.z));
		// Swept screen and dirty unswept border. Preserve the roof edge.
		float reach = length(vec2(p.x-.31*sign(p.x),p.y-.978));
		float blade = (1.-smoothstep(.439,.457,reach))*smoothstep(.36,.77,-p.z);
		float thaw = smoothstep(.44,.86,grit+.37*salt+.32*frost)*(1.-blade*.92);
		PlateUV addr = plate_uv(UV*.55,3);
		vec3 glazing = plate_colour(pane_diffuse,addr);
		vec3 orm = plate_detail(pane_arm,addr);
		relief = plate_detail(pane_nor_gl,addr);
		depth = .051+.33*thaw;
		occlusion = orm.r*(1.-.43*seal);
		base = mix(vec3(.006,.011,.016),vec3(.33,.39,.45),thaw*.063);
		base *= (.92+.33*glazing.g)*(1.-seal*.73);
		base = mix(base,vec3(.108,.067,.039),lines*.72);
		reflected = city*(.119+.35*grazing)*(1.-.95*seal)*(1.-.62*lines);
		SPECULAR = .146;
		metalness = orm.b*.05;
		rough = .052+.061*orm.g+.32*seal+.21*thaw;
	} else if (panel==2) {
		// Finish lanes are authored on the GLB, shared across all wheels.
		float tyre = 1.-step(.23,UV.x);
		float brake = step(.7,UV.x);
		float lip = 1.-smoothstep(.006,.016,abs(radius-.279));
		float sidewall = smoothstep(.296,.34,radius)*(1.-smoothstep(.38,.41,radius));
		float ridge = smoothstep(.021,.038,abs(fract(radius*78.)-.5));
		base = mix(vec3(.079,.087,.098),vec3(.026,.03,.032),brake);
		base += .12*lip;
		base = mix(base,vec3(.006,.008,.009)+.015*sidewall*ridge,tyre);
		base += vec3(.046,.038,.033)*brine*(.46+.54*tyre);
		rough = mix(.262+.28*grit+.22*brake,.81,tyre);
		metalness = .79*(1.-tyre);
		// Transfer the original tyre mould to the circumference. Five
		// complete repeats close at the same angle. No seam at atan's cut.
		vec2 rim_hub = vec2(p.z-(p.z<0. ? -1.35 : 1.28),p.y-.42);
		float contact = smoothstep(.394,.431,length(rim_hub))*tyre;
		if (contact*close>.01) {
			float angle = atan(rim_hub.x,rim_hub.y)*.15915494;
			vec2 surface = vec2(abs(p.x)-.83,angle*2.56);
			vec4 tread = press_stamp(surface,vec2(0.),length(fwidth(p)));
			float groove = contact*(1.-tread.b);
			base *= 1.-.68*groove;
			base += .058*groove*grit;
			rough += .083*groove;
			occlusion *= 1.-.47*groove;
			relief.rg -= .42*tread.rg*contact;
		}
		base *= .28+.72*smoothstep(.0,.31,p.y);
	} else {
		base = mix(vec3(.40,.47,.55),vec3(.76,.82,.86),clamp(.52*grit+.48*salt,0.,1.));
		metalness = 0.;
		rough = .78;
	}
	if (panel<2) {
		vec2 snow_uv = (p.xz+pivot.xz)*.44;
		vec3 flakes = texture(snow_diffuse,snow_uv).rgb;
		vec3 orm = texture(snow_arm,snow_uv).rgb;
		float snow = smoothstep(.32,.82,crust*(ledge+.27+.42*frost)+.33*flakes.g);
		snow *= panel==1 ? .18 : .79;
		base = mix(base,flakes,snow);
		rough = mix(rough,.85+.13*orm.g,snow);
		relief = mix(relief,texture(snow_nor_gl,snow_uv).rgb,snow);
		occlusion *= mix(1.,orm.r,snow);
		depth = mix(depth,1.16,snow);
		metalness *= 1.-snow;
		reflected *= 1.-snow;
	}
	ALBEDO = base;
	METALLIC = metalness;
	ROUGHNESS = clamp(rough,.04,.98);
	NORMAL_MAP = relief;
	NORMAL_MAP_DEPTH = depth*close;
	AO = occlusion;
	EMISSION = reflected;
}
