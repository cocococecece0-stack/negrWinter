shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled,shadows_disabled;
uniform sampler2D detail: repeat_enable,filter_linear_mipmap;
uniform vec3 apex:source_color;
uniform vec3 rim:source_color;
uniform vec3 sun;
uniform float immersion;
uniform vec3 disc;
uniform vec3 moon_dir;
uniform vec2 chrono_bend;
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
	// The temporal fault shears adjacent cloud pieces and starlight.
	// No scene copy or screen-space distortion is required.
	float lock=max(chrono_bend.x,chrono_bend.y);
	if(lock>.001){
		float gap=d.y-.16-.11*dot(d.xz,bearing);
		float ripple=sin(gap*53.-chrono_bend.y*6.28)*exp(-abs(gap)*18.);
		d=normalize(d+vec3(bearing.x,.32,bearing.y)*ripple*.028*lock);
	}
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
	float radius=length(d-disc);
	float lunar_radius=length(d-moon_dir);
	float solar=smoothstep(-.03,.043,disc.y)*(1.-night);
	float dusk=exp(-abs(disc.y)*4.2);
	float toward=pow(max(0.,dot(d,disc)),4.);
	vec3 peach=mix(vec3(.59,.27,.14),vec3(1.,.56,.235),toward);
	float horizon_band=exp(-alt*6.)*dusk;
	sky=mix(sky,peach,horizon_band*(.20+.54*toward)*(1.-weather.x*.62));
	sky+=vec3(.31,.17,.055)*toward*solar*exp(-radius*4.)*(1.-rare.y);
	float banding=exp(-abs(alt-.108)*18.);
	sky+=vec3(.097,.035,.077)*(1.-toward)*dusk*banding*(1.-weather.x);
	float disk=1.-smoothstep(.012,.022,radius);
	float crystal=mix(radius,lunar_radius,night);
	float halo=exp(-abs(crystal-.382)*74.)*optics.x;
	float frost=exp(-abs(crystal-.365)*160.)*optics.x;
	sky+=vec3(.143,.066,.028)*frost;
	vec2 axis=normalize(mix(disc.xz,moon_dir.xz,smoothstep(.32,.72,night))+vec2(.0001));
	float pillar=abs(dot(d.xz,vec2(axis.y,-axis.x)));
	sky+=vec3(.29,.208,.121)*exp(-pillar*194.)*exp(-crystal*5.)*optics.x;
	float disc_factor=1.-rare.y*(1.-smoothstep(.013,.019,length(d-disc+vec3(.002,0.,0.))));
	sky+=rare.y*vec3(.89,.68,.46)*exp(-abs(radius-.019)*216.)*.77;
	sky+=(vec3(1.,.715,.363)*((solar)*(.38*exp(-radius*9.)+2.5*disk*disc_factor)+halo*.38));
	float lunar_disc=1.-smoothstep(.016+.038*rare.z,.023+.039*rare.z,lunar_radius);
	if (night>.001 && lunar_disc>0.) {
		vec2 craters=(d.xy-moon_dir.xy)/(.038+.076*rare.z);
		float maria=textureLod(detail,craters*.51,1.).r;
		float limb=1.-smoothstep(.08,1.,lunar_radius/(.021+.039*rare.z));
		sky+=vec3(.77,.88,1.)*night*mix(.32,1.08,rare.z)*lunar_disc*(.43+.52*maria+.49*limb);
	}
	sky+=vec3(.49,.605,.8)*night*rare.z*exp(-lunar_radius*13.)*.23;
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
	float back=solar*exp(-radius*3.4)+night*.28*exp(-lunar_radius*5.);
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
	// Silver rims and a break in the overcast project towards the
	// true solar bearing. Three existing frequencies, no screen pass.
	float rays=pow(max(.0,1.-cloud),2.)*smoothstep(.445,.74,sunlight+.27*mid);
	sky+=vec3(1.,.68,.37)*rays*(.38+.51*dusk)*back*cirrus*(1.-rare.y);
	if(lock>.001){
		float fold=d.y-.16-.11*dot(d.xz,bearing)-.034*(high_air-.5);
		float glass=exp(-abs(fold)*84.)*lock;
		sky=mix(sky,sky.bgr+vec3(.087,.166,.17),glass);
	}
	if(chrono>.002){
		// Light inside three separated storm heights, not a solid contour.
		float cavity=smoothstep(.36,.67,low)*smoothstep(.33,.77,1.-mid+.18*high_air);
		float distance_light=.55+.45*cos(1.03*moment+12.*mid+4.*p.x);
		float flash=front.y*(.35+.65*distance_light);
		float gap=clamp(.38+.62*cloud-.36*veil,.0,1.);
		float amber=cavity*chrono*gap*smoothstep(.035,.29,alt);
		sky=mix(sky,sky*vec3(.84,.80,1.16),chrono*cloud*.6);
		sky+=mix(vec3(.56,.246,.086),vec3(1.2,.87,.43),flash)*amber*(.23+.37*distance_light+flash);
		sky+=vec3(.41,.22,.072)*chrono*silver*flash;
	}
	// Suppress the darker band between primary and inverted secondary.
	float arc=acos(clamp(dot(-disc,d),-1.,1.));
	sky*=1.-.133*optics.y*smoothstep(.748,.786,arc)*(1.-smoothstep(.844,.884,arc));
	sky+=optics.y*.67*(bow(arc,.741,-1.)+.44*bow(arc,.884,1.))*smoothstep(.002,.095,alt);
	// Only the sky radiance changes. Never draw in front of the terrain.
	vec3 airglow=mix(vec3(.94,.534,.25),vec3(1.,.728,.36),toward);
	sky=mix(sky,airglow,high*dusk*exp(-alt*4.4)*(.34+.29*toward));
	vec3 radiance=mix(rim*.74,sky,smoothstep(-.08,.012,d.y));
	vec3 vapour=mix(rim,apex,.24)*(.79+.28*mid+.23*high_air)+vec3(.16,.106,.06)*toward;
	ALBEDO=mix(radiance,vapour,.91*immersion);
}
