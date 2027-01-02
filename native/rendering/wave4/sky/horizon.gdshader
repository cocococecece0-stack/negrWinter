shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled,shadows_disabled;
// The same height + two slopes as the flyable deck. This is linear data.
uniform sampler2D loft:repeat_enable,filter_linear_mipmap;
uniform bool use_relief=false;
uniform vec4 column; // liquid, frozen, relative camera height, transit
uniform sampler2D detail: repeat_enable,filter_linear_mipmap;
// Existing CC0 pure-sky panorama (see assets/environment_sky/SOURCES.md).
uniform sampler2D coastal_sky: source_color,repeat_enable,filter_linear_mipmap;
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
// Octahedral chart of the upper hemisphere. Angular filtering keeps
// bright stars when a thin point would otherwise fall between pixels.
float star_field(vec2 dome,float size,float pixel){
	vec2 cell=dome*size;
	vec3 h=fract(floor(cell).xyx*vec3(.131,.283,.178));
	h+=dot(h,h.yzx+17.61);
	vec3 seed=fract((h.xxy+h.yxx)*h.zyx);
	vec2 v=fract(cell)-.5+(seed.xy-.5)*.62;
	float rare_star=smoothstep(.924,1.,seed.z);
	float spot=mix(.041,.085,rare_star);
	float radius=spot+min(.217,pixel*size*.37);
	float power=spot/radius;
	return rare_star*power*(1.-smoothstep(.0,radius*radius,dot(v,v)));
}
vec3 bow(float angle,float start,float signum){
	// Overlap adjacent wavelengths. Reverse their order on the outer arc.
	float x=(angle-start)*signum;
	vec3 rgb=(x-vec3(.0,.013,.026))*vec3(86.,93.,89.);
	vec3 shoulder=(x-vec3(.008,.017,.031))*87.;
	return exp(-rgb*rgb)*vec3(.56,.51,.605)+exp(-shoulder*shoulder)*vec3(.276,.155,.21);
}
// BootShell's title dome also consumes this shader. It binds the original
// single-channel detail only, with no dependency on streamed Field assets.
vec3 relief_at(vec2 uv,float bias){
	if(use_relief)return texture(loft,uv,bias).rgb;
	return vec3(texture(detail,uv,bias).r,.5,.5);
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
	float rain=column.x;
	float ice=column.y;
	float opaque=smoothstep(.57,.98,weather.x)*(1.-high);
	float squall=opaque*smoothstep(.24,.95,max(rain,ice));
	float dark=night*(1.-.83*weather.w)*smoothstep(.005,.24,alt)*(1.-opaque);
	if(dark>.001){
		float milky=dot(d,normalize(vec3(.46,-.39,1.)));
		vec2 track=vec2(dot(d,vec3(.9,.17,-.39)),milky);
		float dust=textureLod(detail,track*vec2(.59,2.03),1.).r;
		float knot=textureLod(detail,track*vec2(2.45,6.17),.0).r;
		float stream=milky+.093*(dust-.5);
		float lane=exp(-1100.*stream*stream)*smoothstep(.28,.74,knot);
		float band=exp(-64.*stream*stream)*dark*(.17+.77*dust+.46*knot)*(1.-.86*lane);
		vec2 dome=d.xz/dot(abs(d),vec3(1.));
		float pixel=2./max(1.,VIEWPORT_SIZE.y*PROJECTION_MATRIX[1][1]);
		float stars=star_field(dome,96.,pixel)+.58*star_field(dome,175.,pixel);
		sky+=mix(vec3(.12,.177,.265),vec3(.37,.29,.254),dust)*band*star_gain*.57;
		sky+=mix(vec3(.95,1.03,1.24),vec3(1.13,.91,.69),knot)*stars*(dark+.71*band)*1.54;
	}
	if(rare.w>.001 && dark>.001){
		float shooting=fract(moment*.134);
		vec2 head=vec2(shooting-.57,.83-.45*shooting);
		vec2 tail=d.xy-head;
		sky+=rare.w*dark*vec3(1.2,.94,.78)*smoothstep(-.123,.0,tail.x)*step(tail.x,0.)*exp(-800.*abs(tail.y+.45*tail.x))*sin(shooting*PI);
	}
	if(rare.x>.001)sky+=polar_light(d,moment,rare.x);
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
	// 22 degree ice halo, with a sharp red inner limb and a diffuse exterior.
	float halo=exp(-abs(crystal-.383)*(crystal<.383 ? 137. : 42.))*optics.x;
	sky+=vec3(.082,.123,.187)*halo;
	float frost=exp(-abs(crystal-.365)*160.)*optics.x;
	sky+=vec3(.143,.066,.028)*frost;
	vec2 axis=normalize(mix(disc.xz,moon_dir.xz,smoothstep(.32,.72,night))+vec2(.0001));
	float pillar=abs(dot(d.xz,vec2(axis.y,-axis.x)));
	sky+=vec3(.29,.208,.121)*exp(-pillar*194.)*exp(-crystal*5.)*optics.x;
	float disc_factor=1.;
	// The occulting limb travels on the tangent plane of the *live* sun.
	// Avoid a stationary orange outline or a black disc after the transit.
	if(rare.y>.001){
		vec3 tangent=normalize(cross(disc,vec3(0.,1.,0.))+.00001);
		float limb=length(d-disc+tangent*(.041*column.w));
		disc_factor=1.-rare.y*(1.-smoothstep(.014,.019,limb));
		vec2 v=vec2(dot(d,tangent),dot(d,cross(tangent,disc)))/max(radius,.001);
		float crown=textureLod(detail,v*.247,1.).r;
		float beam=exp(-max(.0,radius-.022)*(19.+31.*crown));
		sky*=1.-rare.y*(.19+.37*exp(-2.1*radius));
		sky+=rare.y*vec3(.91,.754,.592)*(.18*beam+.79*exp(-abs(radius-.019)*216.));
	}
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
	sky+=rare.y*vec3(.98,.88,.69)*exp(-abs(radius-.018)*393.)*.32;
	// The same directional sky dome shows the licensed panorama in fair
	// daylight. All other weather and optical effects keep their original
	// animated procedural appearance. Air origin never pins it to camera UV.
	float fair=smoothstep(.14,.28,disc.y)*(1.-weather.y)
	          *(1.-smoothstep(.36,.65,weather.x))*(1.-smoothstep(.21,.43,weather.z))
	          *(1.-high)*(1.-immersion)*(1.-lock)*(1.-chrono)
	          *(1.-max(max(rare.x,rare.y),max(optics.x,optics.y)))
	          *(1.-max(front.x,front.y));
	float plate_weight=fair*smoothstep(.012,.13,alt)*smoothstep(.067,.23,radius);
	float vapour_mid=.5;
	float vapour_high=.5;
	if(plate_weight<.9999){
		// Intersect two curved strata. Varying optical path and derivative
		// filtering prevent a row of repeated high-frequency horizon bands.
		// The lower scud and the cirrus have separate angular speeds.
		// Two relief taps replace a scalar noise pair. GB gives a normal
		// even in still air, no screen derivatives or ray march.
		vec2 p=d.xz/(sqrt(alt*alt+.087)+alt);
		vec2 q=p*(.294-.046*column.z)+air_origin-drift;
		vec2 upper=p*.57+air_origin*.61-drift*.76;
		vec3 pressure=relief_at(q*.68,.0);
		vec2 warp=pressure.gb-.5;
		float shear=dot(q,vec2(-bearing.y,bearing.x));
		q+=.043*warp+bearing*(.029*shear+.054*(pressure.r-.5))*squall;
		vec3 parcel=relief_at(q+vec2(.21,.73),.0);
		float low=parcel.r;
		vec2 tilted=vec2(.8*q.x+.6*q.y,.8*q.y-.6*q.x);
		float mid=texture(detail,tilted*2.71+.21*drift).r;
		float high_air=texture(detail,upper+.092*warp).r;
		vapour_mid=pressure.r;
		vapour_high=high_air;
		float h=.53*low+.25*pressure.r+.16*mid+.06*high_air;
		float base=.66-.316*weather.x+.058*high;
		float cloud=smoothstep(base-.089,base+.135,h);
		// Contiguous stratus in a squall. Keep relief in the closed parts
		// of the ceiling, rather than punching holes through to the stars.
		float thick=mix(cloud,1.,opaque*(.48+.40*squall));
		vec2 fall=parcel.gb-.5+.49*warp;
		vec3 normal_air=normalize(vec3(-fall.x*2.68,.64,-fall.y*2.68));
		float sunlight=relief_at(q+vec2(.21,.73)+sun.xz*.032,1.15).r;
		float shelter=smoothstep(-.02,.195,sunlight-low-.104*sun.y);
		float relief=dot(normal_air,sun)*.37+.64*(mid-.5)+.53*(h-.5);
		float shade=clamp(.54+relief-.31*shelter,.10,1.);
		float back=(solar*exp(-radius*3.4)+night*.28*exp(-lunar_radius*5.))*(1.-.84*squall);
		float silver=cloud*(1.-smoothstep(base+.033,base+.208,h));
		// A low sun lights the underside, while the zenith enters blue hour.
		float horizon_sun=dusk*exp(-2.85*alt)*(1.-.58*weather.x);
		vec3 dusk_tint=mix(vec3(.358,.197,.149),vec3(.97,.53,.23),toward);
		sky+=dusk_tint*horizon_sun*solar*.16;
		vec3 body=mix(apex*.41+rim*.155,rim*1.13,shade);
		body+=vec3(1.,.592,.285)*back*(.136+.31*shade+.59*silver);
		float veil=smoothstep(.51,.768,high_air+warp.y*.104)*cirrus;
		sky=mix(sky,mix(apex,rim,.76),.42*veil);
		body=mix(body,mix(apex,rim,.52),.33*night);
		body+=dusk_tint*horizon_sun*(.12+.31*silver)*solar;
		// Optical depth grows away from the illuminated edges. Snow
		// receives diffuse ground bounce, rain has a heavier blue base.
		float depth=smoothstep(.24,.83,h+.20*shelter+.13*(1.-alt));
		vec3 underside=mix(apex*.61+rim*.10,rim*.87,shade);
		underside*=vec3(.90,.976,1.03)*(1.-.24*depth-.14*rain);
		underside+=rim*ice*(.095+.177*high_air+.10*(1.-depth));
		body=mix(body,underside,opaque*(.52+.43*squall));
		body+=rim*silver*(.11+.12*shade)*(1.-.85*squall);
		float opacity=thick*mix(.34+.62*weather.z,.986,squall);
		sky=mix(sky,body,opacity*(1.-.58*high));
		sky=mix(sky,rim,(1.-smoothstep(.0,.132,alt))*(.37+.32*weather.x));
		float bank_edge=dot(d.xz,bearing)*.14+.25+.18*(low-.5);
		float roll=front.x*smoothstep(-.078,.109,alt-bank_edge)*(.45+.48*thick);
		sky=mix(sky,mix(apex*.32,rim*.66,smoothstep(.21,.88,mid)),roll*(1.-high));
		sky+=vec3(.53,.702,.92)*front.y*cloud*(.12+.45*high_air);
		// Silver rims and a break in the overcast project towards the
		// true solar bearing. Three existing frequencies, no screen pass.
		float rays=pow(max(.0,1.-thick),2.)*smoothstep(.445,.74,sunlight+.27*mid);
		sky+=vec3(1.,.68,.37)*rays*(.38+.51*dusk)*back*cirrus*(1.-rare.y);
		if(lock>.001){
			float fold=d.y-.16-.11*dot(d.xz,bearing)-.034*(high_air-.5);
			float glass=exp(-abs(fold)*84.)*lock;
			sky=mix(sky,sky.bgr+vec3(.087,.166,.17),glass);
		}
		if(chrono>.002){
			// Light inside three separated storm heights, not a solid contour.
			float cavity=smoothstep(.32,.66,.64*pressure.r+.36*low)
			             *smoothstep(.31,.77,1.-high_air+.08*mid);
			float distance_light=.55+.45*cos(.64*moment+5.*pressure.r+2.*p.x);
			float flash=front.y*(.35+.65*distance_light);
			float gap=clamp(.38+.62*cloud-.36*veil,.0,1.);
			float amber=cavity*chrono*gap*smoothstep(.035,.29,alt);
			// The glow is trapped between billows. Its lit pockets follow
			// the shear field without drawing a line across the horizon.
			float window=smoothstep(.45,.74,.45*high_air+.46*pressure.r+.09*mid);
			float flare=chrono*window*(.16+.79*flash)*(.28+.72*shade);
			sky+=vec3(.73,.493,.249)*flare*gap*smoothstep(.045,.30,alt);
			sky=mix(sky,sky*vec3(.87,.92,1.13)+rim*.09,chrono*thick*.53);
			sky+=mix(vec3(.59,.363,.183),vec3(1.2,.87,.43),flash)*amber*(.22+.29*distance_light+flash);
			sky+=vec3(.41,.22,.072)*chrono*silver*flash;
		}
		// Suppress the darker band between primary and inverted secondary.
		if(optics.y>.001){
			float arc=acos(clamp(dot(-disc,d),-1.,1.));
			float arc_light=optics.y*(1.-smoothstep(.58,.66913,disc.y));
			sky*=1.-.133*arc_light*smoothstep(.748,.786,arc)*(1.-smoothstep(.844,.884,arc));
			float curtain=.68+.31*mid+.16*high_air;
			float trail=exp(-abs(arc-.717)*24.)*(1.-smoothstep(.711,.722,arc));
			sky+=arc_light*curtain*(.366*bow(arc,.73304,-1.)+.148*bow(arc,.89012,1.)+vec3(.087,.087,.128)*trail)*smoothstep(.002,.124,alt);
		}
	}
	if(plate_weight>.001){
		// Equirectangular coordinates. Align the diffuse, baked solar glow
		// with the live sun at azimuth and elevation, leaving the actual
		// procedural solar disc untouched. A minute angular wind drift adds
		// motion without shifting the baked glow out from behind that disc.
		float heading=atan(d.z,d.x+1e-6)-atan(disc.z,disc.x+1e-6);
		float travel=.003*sin(moment*.012)+.004*sin(dot(drift,vec2(12.,7.)));
		float solar_alt=clamp(asin(clamp(disc.y,.001,.999))*(2./PI),.09,.94);
		float elev=asin(clamp(d.y,0.,1.))*(2./PI);
		float photographed=mix(elev*.524/solar_alt,
		                       .524+(elev-solar_alt)*.476/(1.-solar_alt),
		                       step(solar_alt,elev));
		vec2 sky_uv=vec2(heading/TAU+.601+travel,.5-.5*photographed);
		vec3 plate=textureLod(coastal_sky,sky_uv,.12).rgb;
		// The shipped RGB bake intentionally desaturates the source photo.
		// Restore the cold sky chroma without replacing the photo's cloud
		// shading by a thresholded silhouette. Respect both colour pipelines.
		vec3 perceptual=OUTPUT_IS_SRGB?plate:pow(max(plate,vec3(0.)),vec3(1./2.2));
		float luminance=dot(perceptual,vec3(.2126,.7152,.0722));
		float blue_chroma=smoothstep(.024,.086,perceptual.b-perceptual.r);
		float ice_light=smoothstep(.74,.93,luminance)*(1.-.65*blue_chroma);
		vec3 filter_colour=mix(vec3(.49,.79,1.06),vec3(.99,.995,1.015),ice_light);
		if(!OUTPUT_IS_SRGB) filter_colour=pow(filter_colour,vec3(2.2));
		plate*=filter_colour;
		sky=mix(sky,plate,plate_weight*(.97+.03*smoothstep(.89,.9999,plate_weight)));
	}
	// Only the sky radiance changes. Never draw in front of the terrain.
	vec3 airglow=mix(vec3(.94,.534,.25),vec3(1.,.728,.36),toward);
	sky=mix(sky,airglow,high*dusk*exp(-alt*4.4)*(.34+.29*toward));
	vec3 radiance=mix(rim*.74,sky,smoothstep(-.08,.012,d.y));
	// Broader, softer lobes in the crossing. Fine angular noise here
	// reads like a ceiling pinned to the eye during a fast ascent.
	vec3 vapour=mix(rim,apex,.32)*(.72+.13*vapour_mid+.12*vapour_high)
	             +vec3(.186,.134,.087)*toward*(1.-squall);
	ALBEDO=mix(radiance,vapour,.91*immersion);
}
