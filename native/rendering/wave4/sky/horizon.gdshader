shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled,shadows_disabled;
uniform sampler2D detail: repeat_enable,filter_linear_mipmap;
uniform vec3 apex:source_color;
uniform vec3 rim:source_color;
uniform vec3 sun;
uniform vec4 weather; // cloud, night, density, city spill
uniform vec4 rare; // aurora, eclipse, lunar disc, streaks
uniform vec2 optics; // halo, bow
uniform vec2 drift;
uniform float moment;
uniform float chrono;
uniform float high;
uniform vec3 front;
uniform vec2 bearing;
uniform vec2 air_origin;
uniform float cirrus;
uniform float star_gain;
varying vec3 direction;
#include "res://native/rendering/wave4/sky/aurora.gdshaderinc"
void vertex(){
	direction=VERTEX;
	vec4 p=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*VERTEX,1.);
	POSITION=vec4(p.xy,CLIP_SPACE_FAR*p.w,p.w);
}
float star_field(vec3 d,float size){
	vec3 cell=d*size;
	vec3 key=floor(cell);
	float pick=fract(dot(fract(key*.1031),fract(key.zxy*.2337)+17.13));
	float width=max(.048,size*.00085);
	float dist=length(fract(cell)-.5);
	return smoothstep(.84,1.,pick)*(1.-smoothstep(.02,width,dist));
}
vec3 bow(float angle, float start, float signum){
	vec3 arc=vec3(0.,.014,.027)*signum+start;
	vec3 diff=(angle-arc)*99.;
	return exp(-diff*diff)*vec3(.73,.59,.85);
}
void fragment(){
	vec3 d=normalize(direction);
	float alt=max(0.,d.y);
	vec3 sky=mix(rim,apex,smoothstep(.0,.84,sqrt(alt)));
	float night=weather.y;
	float dark=night*(1.-.83*weather.w)*smoothstep(.005,.24,alt);
	float milky=dot(d,normalize(vec3(.46,-.39,1.)));
	float dust=textureLod(detail,d.xy*2.+d.zy*.69,1.).r;
	float band=exp(-91.*milky*milky)*dust*dark;
	sky+=vec3(.2,.26,.44)*band*(.37+dust)*star_gain;
	sky+=dark*(star_field(d,94.)+.45*star_field(d,160.))*vec3(1.,1.09,1.34)*1.62;
	float shooting=fract(moment*.134);
	vec2 head=vec2(shooting-.57,.83-.45*shooting);
	vec2 tail=d.xy-head;
	sky+=rare.w*dark*vec3(1.2,.94,.78)*smoothstep(-.123,.0,tail.x)*step(tail.x,0.)*exp(-800.*abs(tail.y+.45*tail.x))*sin(shooting*PI);
	sky+=polar_light(d,moment,rare.x);
	float radius=length(d-sun);
	float disk=1.-smoothstep(.012,.022,radius);
	float halo=exp(-abs(radius-.38)*110.)*optics.x;
	float disc_factor=1.-rare.y*(1.-smoothstep(.013,.019,length(d-sun+vec3(.002,0.,0.))));
	sky+=rare.y*vec3(.89,.68,.46)*exp(-abs(radius-.019)*216.)*.77;
	sky+=(vec3(1.,.715,.363)*((1.-night)*(.38*exp(-radius*9.)+2.5*disk*disc_factor)+halo*.38));
	float lunar_disc=1.-smoothstep(.016+.038*rare.z,.023+.039*rare.z,radius);
	if (night>.001 && lunar_disc>0.) {
		vec2 craters=(d.xy-sun.xy)/(.038+.076*rare.z);
		float maria=textureLod(detail,craters*.51,1.).r;
		float limb=1.-smoothstep(.08,1.,radius/(.021+.039*rare.z));
		sky+=vec3(.77,.88,1.)*night*mix(.32,1.08,rare.z)*lunar_disc*(.43+.52*maria+.49*limb);
	}
	sky+=vec3(.49,.605,.8)*night*rare.z*exp(-radius*13.)*.23;
	// The occulting disc must also shade the surrounding bright sky.
	sky=mix(sky,vec3(.008,.013,.024),(1.-disc_factor)*.96);
	sky+=rare.y*vec3(1.28,.54,.16)*exp(-abs(radius-.018)*516.);
	// Intersect two curved strata. Varying optical path and derivative
	// filtering prevent a row of repeated high-frequency horizon bands.
	vec2 p=d.xz/(sqrt(alt*alt+.087)+alt);
	vec2 q=p*.286+air_origin-drift;
	vec2 upper=p*.57+air_origin*.61-drift*.76;
	vec2 warp=vec2(texture(detail,q*.42).r,texture(detail,q.yx*.49+.38).r)-.5;
	q+=.058*warp;
	float low=texture(detail,q,1.15).r;
	float mid=texture(detail,vec2(.8*q.x+.6*q.y,.8*q.y-.6*q.x)*2.71+.21*drift).r;
	float high_air=texture(detail,upper+.093*warp).r;
	float h=low*.77+mid*.155+high_air*.075;
	float base=.696-.387*weather.x+.058*high;
	float cloud=smoothstep(base-.065,base+.172,h);
	float sunlight=texture(detail,q+sun.xz*.016,1.15).r;
	float shade=clamp(.473+(low-sunlight)*1.14+.29*(h-base),.14,.93);
	float back=(1.-night)*exp(-radius*3.4);
	float silver=cloud*(1.-smoothstep(base+.033,base+.208,h));
	vec3 body=mix(apex*.41+rim*.155,rim*1.13,shade);
	body+=vec3(1.,.592,.285)*back*(.136+.31*shade+.59*silver);
	float veil=smoothstep(.51,.768,high_air+warp.y*.104)*cirrus;
	sky=mix(sky,mix(apex,rim,.76),.42*veil);
	body=mix(body,mix(apex,rim,.52),.33*night);
	sky=mix(sky,body,cloud*(.28+.71*weather.z)*(1.-.58*high));
	sky=mix(sky,rim,(1.-smoothstep(.0,.132,alt))*(.37+.32*weather.x));
	float bank_edge=dot(d.xz,bearing)*.14+.25+.18*(low-.5);
	float roll=front.x*(1.-smoothstep(.009,.123,abs(alt-bank_edge)));
	sky=mix(sky,mix(apex*.32,rim*.66,smoothstep(.21,.88,mid)),roll*(1.-high));
	sky+=vec3(.53,.702,.92)*front.y*cloud*(.12+.45*high_air);
	if(front.z>.001){
		// Brief suspended seam near the head of the canal, in world space.
		float fold=abs(d.y-.13-.08*d.x-.06*(high_air-.5));
		sky+=vec3(.184,.293,.315)*(1.-smoothstep(.001,.008+fwidth(fold),fold))*front.z;
	}
	if(chrono>.002){
		float vein=abs(low+.23*mid-.612+.04*sin(moment*.49));
		float trace=(1.-smoothstep(.0,.007+fwidth(vein),vein));
		float ember=.65+.35*sin(moment*1.87+4.*p.x);
		sky+=vec3(.75,.396,.112)*chrono*cloud*trace*ember*smoothstep(.03,.32,alt);
	}
	// Suppress the darker band between primary and inverted secondary.
	float arc=acos(clamp(dot(-sun,d),-1.,1.));
	sky*=1.-.133*optics.y*smoothstep(.748,.786,arc)*(1.-smoothstep(.844,.884,arc));
	sky+=optics.y*.67*(bow(arc,.741,-1.)+.44*bow(arc,.884,1.))*smoothstep(.002,.095,alt);
	ALBEDO=mix(rim*.74,sky,smoothstep(-.08,.012,d.y));
}
