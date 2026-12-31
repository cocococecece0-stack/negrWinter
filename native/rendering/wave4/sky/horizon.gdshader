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
	sky+=vec3(.2,.26,.44)*band*(.45+dust);
	sky+=dark*(star_field(d,94.)+.45*star_field(d,160.))*vec3(1.,1.09,1.34)*1.62;
	float shooting=fract(moment*.134);
	vec2 head=vec2(shooting-.57,.83-.45*shooting);
	vec2 tail=d.xy-head;
	sky+=rare.w*dark*vec3(1.2,.94,.78)*smoothstep(-.123,.0,tail.x)*step(tail.x,0.)*exp(-800.*abs(tail.y+.45*tail.x))*sin(shooting*PI);
	sky+=polar_light(d,moment,rare.x);
	float radius=length(d-sun);
	float disk=1.-smoothstep(.012,.022,radius);
	float halo=exp(-abs(radius-.38)*110.)*optics.x;
	float disc_factor=(1.-.88*rare.y);
	sky+=(vec3(1.,.715,.363)*((1.-night)*(.38*exp(-radius*9.)+2.5*disk*disc_factor)+halo*.38));
	sky+=vec3(.77,.88,1.)*night*mix(.32,1.08,rare.z)*(1.-smoothstep(.016+.038*rare.z,.023+.039*rare.z,radius));
	vec2 p=d.xz/max(.078,alt+.079);
	float low=textureLod(detail,p*.136+drift,1.).r;
	float mid=textureLod(detail,p*.387-drift.yx,1.3).r;
	float high_air=textureLod(detail,p*vec2(.27,1.57)+drift*.52,1.72).r;
	float cloud=smoothstep(.73-.43*weather.x,.96-.43*weather.x,.68*low+.22*mid+.10*high_air);
	vec3 body=mix(apex*.48,rim,mid*.81+.17);
	body+=vec3(.84,.44,.215)*exp(-radius*3.)*(1.-night)*(.29+high*.46);
	sky=mix(sky,body,cloud*(.34+.64*weather.z));
	sky+=.055*sky*high_air;
	if(chrono>.002){
		float vein=abs(low+.23*mid-.612+.04*sin(moment*.49));
		float trace=(1.-smoothstep(.0,.007+fwidth(vein),vein));
		float ember=.65+.35*sin(moment*1.87+4.*p.x);
		sky+=vec3(.75,.396,.112)*chrono*cloud*trace*ember*smoothstep(.03,.32,alt);
	}
	float arc=acos(clamp(dot(-sun,d),-1.,1.));
	sky+=optics.y*(bow(arc,.741,-1.)+.44*bow(arc,.884,1.))*smoothstep(.002,.095,alt);
	ALBEDO=mix(rim*.74,sky,smoothstep(-.08,.012,d.y));
}
