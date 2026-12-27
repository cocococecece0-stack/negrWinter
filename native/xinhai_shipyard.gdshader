shader_type spatial;
uniform sampler2D mill : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D mill_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D mill_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D steel : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D steel_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D steel_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D slab : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slab_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D slab_arm : repeat_enable, filter_linear_mipmap;
uniform sampler2D pavers : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pavers_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D pavers_arm : repeat_enable, filter_linear_mipmap;
uniform bool night;
uniform bool wet;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
varying vec2 metres;
varying vec3 site;
varying flat float kind;
varying flat vec3 paint;

void vertex(){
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
		rough = clamp(.12+.28*grain.y,.17,.39);
	} else if(kind==17.) {
		rgb = vec3(.017,.014,.012);
		rough = wet ? .32 : .87;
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
		vec2 st = apron ? metres*.5 : metres/2.1023;
		vec3 concrete = apron ? texture(pavers,st).rgb : texture(slab,st).rgb;
		rgb *= concrete*(apron ? 1.69 : 2.92);
		if(near_m>0.){
			vec2 arm = apron ? texture(pavers_arm,st).rg : texture(slab_arm,st).rg;
			bump = apron ? texture(pavers_n,st).rgb : texture(slab_n,st).rgb;
			rough = arm.y;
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
				if(wet) {
					// Fill low, occluded parts of the scan first. A roof
					// over the west stacks keeps their centre strip dry.
					float exposed = west ? smoothstep(2.24,3.69,abs(across-7.)) : 1.;
					float low = texture(mill_arm,site.xz*.087).g;
					float pool = smoothstep(.08,.23,1.-arm.r+.17*film+.25*joint+.4*(.24-concrete.g)+.51*(low-.55));
					float water = exposed*(.31+.67*pool)*near_m;
					rough = mix(rough,.115,water);
					bump.xy = mix(bump.xy,vec2(.5),water*.8);
					rgb *= 1.-water*.39;
					// Intersect the reflected ray with the gallery's
					// lowest service-light plane, in local metres.
					vec2 hit = site.xz+ray.xz*5.98/max(.05,ray.y);
					vec2 delta = vec2(max(abs(abs(hit.x+20.)-6.)-3.,0.),abs(abs(hit.y)-5.26));
					float spec = 1./(1.+dot(delta,delta)*1.84);
					glow += water*smoothstep(.1,.3,ray.y)*spec*vec3(.47,.27,.09);
					glow += sky*water*(.016+.19*pow(grazing,5.));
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
			float oxide = kind==6. ? wear*(.085+.36*sill) : 0.;
			if(kind==6.) {
				float streaks = texture(mill,st*vec2(3.8,.32)).r;
				rgb *= clamp(.47+2.6*coat.r+1.4*streaks,.38,1.28)*(1.-.37*sill);
			}
			rgb *= mix(1.,clamp(.49+3.25*coat.g,.44,1.45),near_m);
			rgb = mix(rgb,vec3(.31,.087,.028)*ao,oxide*near_m);
			rough = mix(.41,clamp(arm.g,.22,.91),near_m)+.14*oxide;
			metal *= (1.-oxide)*(.81+.19*arm.b);
			if(wet) rough *= .67;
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
