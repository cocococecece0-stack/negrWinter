shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D diff : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nor_gl : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D arm : filter_linear_mipmap_anisotropic;
uniform vec3 trim : source_color = vec3(0.32,0.47,0.49);
uniform vec3 light_color : source_color = vec3(0.86,0.94,1.);
uniform int kmh = 0;
uniform float light_power = 1.0;
varying flat int code;
void vertex() {
	code=int(floor(UV2.x*64.0));
}
// Top, upper right, lower right, bottom, lower left, upper left, middle.
const int digits[10] = int[10](63,6,91,79,102,109,125,7,127,111);
void fragment() {
	bool alloy=code==1 || code==3 || code==9;
	bool cloth=code==7 || code==8;
	vec2 cell=vec2(alloy || cloth ? 0.5 : 0.0,cloth ? 0.5 : 0.0);
	vec2 st=UV/(cloth ? .1 : 2.)+vec2(.37,.54);
	vec2 at=cell+(.00391+.49218*fract(st));
	vec2 dx=dFdx(st)*.49218;
	vec2 dy=dFdy(st)*.49218;
	vec3 pigment=textureGrad(diff,at,dx,dy).rgb;
	vec3 orm=textureGrad(arm,at,dx,dy).rgb;
	vec3 grain=textureGrad(nor_gl,at,dx,dy).rgb;
	bool mapped=cloth || alloy || code==0;
	vec3 base=vec3(.023,.029,.038);
	if(code==0) base=vec3(.36,.22,.12);
	if(code==1) base=vec3(.49,.52,.54);
	if(code==3) base=vec3(.58,.08,.036);
	if(code==7) base=trim;
	if(code==8) base=vec3(.87,.38,.054);
	if(code==9) base=vec3(.56,.32,.12);
	ALBEDO=mapped ? base*(vec3(.46)+pigment*1.18) : base;
	METALLIC=alloy ? max(.71,orm.b) : .0;
	ROUGHNESS=alloy ? clamp(orm.g*.63,.22,.49) : (cloth ? clamp(orm.g,.69,.93) : .68);
	if(code==0) ROUGHNESS=clamp(orm.g,.38,.66);
	if(code==6) ROUGHNESS=.17;
	NORMAL_MAP=grain;
	NORMAL_MAP_DEPTH=cloth ? .76 : (mapped ? .42 : .0);
	AO=mapped ? orm.r : 1.;
	if(code==4 || code==5) {
		ALBEDO=code==4 ? light_color : vec3(.74,.05,.018);
		EMISSION=ALBEDO*light_power;
		ROUGHNESS=.23;
	}
	if(code>=10) {
		int n=(code-10)/7;
		int scale=n==0 ? 1 : (n==1 ? 10 : 100);
		int segment=(code-10)%7;
		bool on=(n==0 || kmh>=scale) && ((digits[(kmh/scale)%10] & (1<<segment))!=0);
		EMISSION=on ? 1.45*light_color : vec3(0.);
	}
}
