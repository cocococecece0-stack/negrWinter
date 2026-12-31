vec3 rv_eye=mat3(INV_VIEW_MATRIX)*(-VIEW);
vec3 rv_refl=reflect(rv_eye,normalize(rv_n+vec3(NORMAL_MAP.x-.5,0.,NORMAL_MAP.y-.5)*.33));
EMISSION+=polar_light(rv_refl,rv_seconds,rv_aurora)*rv_top*(1.-smoothstep(.24,.78,ROUGHNESS))*.26;
float rv_a=dot(rv_p.xz,vec2(.63,.77));
float rv_b=dot(rv_p.xz,vec2(.87,-.42));
float rv_light=pow(.5+.25*sin(rv_a*7.+rv_seconds)+.25*cos(rv_b*8.7-rv_seconds*.65),6.);
EMISSION+=vec3(.12,.245,.25)*rv_light*rv_under*rv_top;
// Wide glancing reflection from the active sky and actual lamp sockets.
float rv_glaze=(1.-smoothstep(.18,.56,ROUGHNESS))*rv_top*rv_near;
if(rv_glaze>.012) {
	float rv_angle=1.-clamp(dot(rv_n,-rv_eye),0.,1.);
	vec3 rv_sky=mix(rv_horizon,rv_apex,smoothstep(.08,.82,rv_refl.y));
	EMISSION+=rv_glaze*rv_open*(rv_sky*(.013+.195*pow(rv_angle,4.))
		+rv_return(rv_p,rv_refl,ROUGHNESS*.24)*(.12+.29*CityLightPhase));
}
