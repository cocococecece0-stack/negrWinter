shader_type spatial;
// Baked car-space metres. Both the seam masks and the salt follow the
// stationary vehicle's original body curves and two axle locations.
uniform vec3 lacquer : source_color = vec3(.12,.14,.16);
uniform sampler2D town : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D deposits : filter_linear_mipmap, repeat_enable;
uniform int panel = 0;
uniform float night = 0.;
uniform float frost = .36;
varying vec3 p;
void vertex() {
	p = VERTEX;
}
void fragment() {
	float z = p.z<0. ? p.z+1.35 : p.z-1.28;
	vec2 hub = vec2(z,p.y-.42);
	float radius = length(hub);
	vec2 film_uv = vec2(p.z+.26*p.x,p.y+.43*p.x);
	float grit = texture(deposits,film_uv*vec2(1.21,.88)).r;
	float salt = texture(deposits,film_uv*vec2(2.1,.21)).r;
	float side = smoothstep(.59,.84,abs(p.x));
	float arch = 1.-smoothstep(.034,.17,abs(radius-.477));
	float mud = clamp((1.-smoothstep(.15,.92,p.y+salt*.17))+.73*arch*side,0.,1.);
	float brine = smoothstep(.13,.66,.61*grit+.32*salt+.28*mud+.12*frost);
	vec3 city = vec3(0.);
	float grazing = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	if (panel<2) {
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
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
	float metal = .42;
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
		rough = .174+.47*mud+.14*brine;
		metal *= 1.-.7*mud;
		reflected = city*(.046+.285*grazing)*(1.-mud);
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
		float thaw = smoothstep(.52,.8,grit+.37*salt+.32*frost);
		base = mix(vec3(.006,.011,.016),vec3(.33,.39,.45),thaw*.063);
		base *= 1.-seal*.73;
		base = mix(base,vec3(.108,.067,.039),lines*.72);
		reflected = city*(.049+.138*grazing)*(1.-.95*seal)*(1.-.62*lines);
		SPECULAR = .146;
		metal = .09;
		rough = .125+.26*seal+.31*thaw;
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
		metal = .79*(1.-tyre);
		base *= .28+.72*smoothstep(.0,.31,p.y);
	} else {
		base = mix(vec3(.40,.47,.55),vec3(.76,.82,.86),clamp(.52*grit+.48*salt,0.,1.));
		metal = 0.;
		rough = .78;
	}
	if (panel<2) {
		float snow = clamp(crust*(ledge+.14+.39*frost),0.,.87);
		base = mix(base,vec3(.48,.54,.59),snow*(panel==1 ? .135 : .53));
		rough = mix(rough,.87,snow);
		metal *= 1.-snow;
		reflected *= 1.-snow;
	}
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = reflected;
}
