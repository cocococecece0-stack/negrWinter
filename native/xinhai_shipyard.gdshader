shader_type spatial;
#include "res://native/xinhai_surfaces/weather.gdshaderinc"
uniform sampler2D mill : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D mill_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D mill_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D steel : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D steel_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D steel_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D slab : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slab_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D slab_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D deck : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D deck_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
// Non-zero only for the existing HX 07 bridge. Other instances of
// the yard material retain their imported local coordinates.
instance uniform vec2 hoist;
uniform bool night;
uniform bool wet;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
varying vec2 metres;
varying vec3 site;
varying flat float kind;
varying flat vec3 paint;

void vertex(){
	if (hoist.y>0. || hoist.x!=0.) {
		// The lower tackle is rigid, only the free span of cable pays out.
		VERTEX.y += hoist.y*(1.-smoothstep(4.38,6.08,VERTEX.y));
		vec2 hub = vec2(sign(VERTEX.x)*.87,6.093);
		if (abs(abs(VERTEX.z)-6.)<.30 && distance(hub,VERTEX.xy)<.162) {
			float a = -hoist.x/.16;
			mat2 turn = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
			VERTEX.xy = hub+turn*(VERTEX.xy-hub);
			NORMAL.xy = turn*NORMAL.xy;
		}
	}
	vec3 ref = abs(NORMAL.y)>.95 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(ref,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	metres = vec2(dot(VERTEX,TANGENT),dot(VERTEX,BINORMAL));
	site = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(12000.,0.,300.);
	kind = UV.x;
	paint = COLOR.rgb*COLOR.rgb;
}
void fragment(){
	float near_m = 1.-smoothstep(24.,65.,length(VERTEX));
	float grazing = 1.-clamp(dot(VIEW,NORMAL),0.,1.);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	vec3 sky = mix(horizon,zenith,smoothstep(.0,.61,ray.y));
	vec3 rgb = paint;
	vec3 glow = vec3(0.);
	float metal = 0.;
	float rough = .76;
	float ao = 1.;
	vec3 bump = vec3(.5,.5,1.);
	if(kind==18.) {
		rgb = paint*.44;
		rough = .84;
	} else if(kind==16.) {
		// Longitudinal polishing along the crane's wheel path.
		vec2 grain = texture(mill_arm,metres*vec2(.32,6.)).rg;
		rgb = vec3(.43,.46,.48)*(.64+.38*grain.x);
		metal = .92;
		rough = .149+.107*grain.y;
		bump.xy += .13*(texture(mill_n,metres*vec2(.32,6.)).rg-.5);
	} else if(kind==17.) {
		rgb = vec3(.017,.014,.012);
		rough = mix(.87,.32,world_film.y);
		ao = .47;
	} else if(kind==2.) {
		rgb = mix(paint*.67,sky,.29+.63*pow(grazing,4.));
		rough = .17;
		metal = .23;
		if(night) {
			float occupied = step(.54,fract(floor((site.x+2.15)/4.3)*.381+floor(site.y/3.)*.73));
			glow = vec3(.81,.48,.21)*mix(.028,.29,occupied);
		}
	} else if(kind==3.) {
		glow = paint*(night ? .78 : .08);
		rough = .32;
	} else if(kind==0. || kind==15.) {
		bool apron = kind==15.;
		// Formwork belongs on the walls only. Break the industrial apron at
		// its existing saw cuts and change the origin per concrete pour.
		vec2 pour = floor((site.xz+vec2(.85,1.8))/vec2(4.5,3.6)+.5);
		float lot = xh_hash(pour);
		vec2 uv = metres*.5 + vec2(lot,fract(lot*17.));
		vec2 dx = dFdx(metres)*.5;
		vec2 dy = dFdy(metres)*.5;
		vec2 st = metres/2.1023;
		vec4 bed = vec4(0.);
		if (apron) {
			bed = textureGrad(deck,uv,dx,dy);
			float luma = pow(bed.r,2.2);
			rgb = vec3(1.04,.985,.913)*luma*(.81+.28*lot);
		} else {
			rgb *= texture(slab,st).rgb*2.81;
		}
		if(near_m>0.){
			vec2 arm = apron ? bed.ba : texture(slab_arm,st).rg;
			bump = apron ? textureGrad(deck_n,uv,dx,dy).rgb : texture(slab_n,st).rgb;
			rough = clamp(arm.y,.65,.95);
			ao = arm.x;
			if(apron){
				bool west = site.x<0.;
				float across = abs(site.z);
				float dx = west ? abs(site.x+20.)-11.4 : abs(site.x-32.)-7.;
				float dz = abs(across-(west ? 7. : 6.))-(west ? 1.5 : 2.);
				float edge = length(max(vec2(dx,dz),vec2(0.)));
				float rail = abs(abs(across-2.515)-.385);
				float film = 1.-smoothstep(.05,.35,rail);
				// Saw cuts in 4.5 x 3.6 m pours with aggregate at the edges.
				vec2 seam = abs(fract((site.xz+vec2(.85,1.8))/vec2(4.5,3.6))-.5)*vec2(4.5,3.6);
				float cut = min(seam.x,seam.y);
				float joint = 1.-smoothstep(.004,.013+.018*(1.-arm.x),cut);
				float contact = (1.-smoothstep(.0,.54,edge))*.56+film*.24;
				vec2 cabinet = abs(site.xz-vec2(24.,-1.35))-vec2(.97,.37);
				contact += .83*(1.-smoothstep(.0,.29,length(max(cabinet,vec2(0.)))));
				contact = min(.92,contact+.51*joint+.11*(1.-smoothstep(.0,.08,cut)));
				rgb *= 1.-contact*near_m;
				ao *= 1.-.67*contact*near_m;
				// Two wheel paths through the loading aisle. Track width
				// follows the parked forklift. The arc meets the straight tangentially.
				float hand = west ? -1. : 1.;
				vec2 turn = vec2(site.x*hand-26.,site.z*hand-5.);
				float lateral = turn.x<0. ? turn.y+5. : length(turn)-5.;
				float track = abs(abs(lateral)-.687);
				float tyre = (1.-smoothstep(.057,.166,track))*(1.-smoothstep(-.42,.0,turn.y));
				float low = 1.-smoothstep(.81,.893,bed.g);
				vec2 grit = vec2(arm.r,low);
				// Accumulation between the steel flange and concrete follows
				// the measured pits, including where the apron is sheltered.
				float rust = (1.-smoothstep(.06,.48,rail))*(.27+.68*low);
				rgb *= mix(vec3(1.),vec3(.64,.41,.29),rust);
				rgb *= 1.-.29*low-.17*joint;
				ao *= 1.-.31*low;
				rough = mix(rough,.44,film*.81);
				bump.xy = .5+(bump.xy-.5)*(1.29-.54*film);
				// This is the single electric forklift parked in the north-west
				// bay; local rear axle (-1.68, +/- .687) faces towards -X.
				// A reversing arc starts tangent to the actual rear tyres.
				vec2 rear = site.xz-vec2(-15.32,7.);
				float t = clamp(rear.x/6.8,0.,1.);
				float fall = t*t*(3.-2.*t);
				float slope = 1.9*6.*t*(1.-t)/6.8;
				float across_path = (rear.y+1.9*fall)*inversesqrt(1.+slope*slope);
				float gap = abs(abs(across_path)-.687);
				float pressure = smoothstep(-.46,.15,rear.x)*(1.-smoothstep(5.5,6.8,rear.x));
				float bay_rut = (1.-smoothstep(.061,.148,gap))*pressure;
				float rubber = max(tyre,bay_rut)*smoothstep(.26,.87,grit.y+.38*(1.-arm.x));
				// Twin fork scuffs from loading pallets. Preserve recesses in
				// the scan and the concrete saw cuts, not immaculate stripes.
				vec2 fork = site.xz-vec2(-19.05,7.);
				float nick = (1.-smoothstep(.012,.052,abs(abs(fork.y)-.447)))
					*smoothstep(-2.66,-1.82,fork.x)*(1.-smoothstep(.12,.59,fork.x))
					*(1.-joint)*smoothstep(.32,.76,bed.g);
				rgb = mix(rgb,rgb*1.34+vec3(.021,.018,.014),nick*near_m);
				vec2 patch = site.xz-vec2(west ? -13.1 : 27.8,west ? 1.74 : -2.04);
				float oil = 1.-smoothstep(.49,.92,length(patch*vec2(.68,1.35))+.44*(grit.y-.5)+.23*(arm.x-.7));
				rgb *= 1.-.34*rubber;
				rgb = mix(rgb,rgb*vec3(.35,.31,.27),oil);
				rough = mix(rough,.283+.084*grit.x,oil);
				if(world_film.y>.001) {
					vec2 sat = xh_wetness(site.xz+vec2(0.,300.),.14*film+.09*joint+.26*(low-.42),xh_yard_exposure(site.xz),1.-arm.r,world_film.y);
					rgb *= 1.-.31*sat.x;
					rough = mix(rough,.41+.13*arm.y,sat.x*(1.-oil));
					rough = mix(rough,.092,sat.y);
					bump.xy = mix(bump.xy,vec2(.5),sat.y*.84);
				}
			}
		}
	} else {
		metal = kind==5. || kind==6. ? .02 : .24;
		rough = .48;
		if(near_m>0.){
			vec2 st = metres*.4;
			bool iron = kind==6. || (kind==1. && max(paint.r,paint.b)-min(paint.r,paint.b)<.12);
			vec3 coat = iron ? texture(mill,st).rgb : texture(steel,st).rgb;
			vec3 arm = iron ? texture(mill_arm,st).rgb : texture(steel_arm,st).rgb;
			bump = iron ? texture(mill_n,st).rgb : texture(steel_n,st).rgb;
			if(iron && kind==1.) metal = .82;
			ao = arm.r;
			float wear = smoothstep(.61,.93,arm.g+.38*(1.-ao));
			float sill = 1.-smoothstep(.22,1.65,site.y);
			float edge_wear = 1.-smoothstep(.01,.093,abs(fract(metres.y*1.32)-.5));
			float oxide = kind==6. ? wear*(.085+.36*sill+.14*edge_wear) : 0.;
			if(kind==6.) {
				float streaks = texture(mill,st*vec2(3.8,.32)).r;
				rgb *= clamp(.47+2.6*coat.r+1.4*streaks,.38,1.28)*(1.-.37*sill);
			}
			rgb *= mix(1.,clamp(.49+3.25*coat.g,.44,1.45),near_m);
			rgb = mix(rgb,vec3(.31,.087,.028)*ao,oxide*near_m);
			rough = mix(.41,clamp(arm.g,.22,.91),near_m)+.14*oxide;
			metal *= (1.-oxide)*(.81+.19*arm.b);
			rough *= 1.-.33*world_film.y;
		}
	}
	ALBEDO = rgb;
	ROUGHNESS = clamp(rough,.09,.98);
	METALLIC = metal;
	AO = mix(1.,ao,near_m);
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = .66*near_m;
	EMISSION = glow;
}
