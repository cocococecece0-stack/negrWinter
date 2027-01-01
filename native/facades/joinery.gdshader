shader_type spatial;
#include "res://native/facades/surfaces.gdshaderinc"
uniform bool night = false;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform sampler2D inlay : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
varying vec2 metres;
varying vec2 pane;
varying vec3 world;
varying flat vec3 outward;
varying flat vec3 base;
varying flat float kind;
varying float occlusion;

void vertex(){
	vec3 pivot = MODEL_MATRIX[3].xyz-vec3(12000.,0.,0.);
	world = pivot+mat3(MODEL_MATRIX)*VERTEX;
	outward = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	kind = round(UV.x);
	pane = vec2(mod(UV.y,2.),step(2.,UV.y));
	bool authored = UV.y>=8.;
	base = authored ? COLOR.rgb : COLOR.rgb*COLOR.rgb;
	occlusion = COLOR.a;
	if(authored) {
		metres = UV2;
		float variety = fract(dot(floor(pivot.xz/50.),vec2(.387,.631)));
		if(UV.y==9.) base *= mix(vec3(.54,.6,.57),vec3(1.23,1.,.81),variety);
		if(UV.y==10.) base *= mix(vec3(.47,.62,.68),vec3(1.,1.24,1.03),variety);
	} else {
		vec3 axis = abs(NORMAL.y)>.92 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
		TANGENT = normalize(cross(axis,NORMAL));
		BINORMAL = cross(NORMAL,TANGENT);
		vec3 p = VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
		metres = vec2(dot(p,TANGENT),-dot(p,BINORMAL));
	}
}

void fragment(){
	float range_m = length(VERTEX);
	float detail = 1.-smoothstep(21.,59.,range_m);
	float close_view = 1.-smoothstep(10.,31.,range_m);
	vec3 albedo = base;
	vec3 glow = vec3(0.);
	vec3 bump = vec3(.5,.5,1.);
	float cavity = occlusion;
	float rough = .62;
	float metal = 0.;
	bool window = kind>=11. && kind<=26.;
	if(kind==2. || window) {
		float grazing = 1.-clamp(dot(VIEW,NORMAL),0.,1.);
		float fresnel = .08+.88*pow(grazing,4.);
		float id = kind-11.;
		float seed = fract(dot(floor(world.xz*.25),vec2(.395,.816))+floor(world.y/3.15)*.79);
		vec3 patina = texture(finish_map,vec3(metres/1.7,7.)).rgb;
		bump.xy += (patina.xy-.5)*.08*close_view;
		rough = mix(.154+.087*seed,patina.b,close_view);
		albedo *= .41+.18*seed;
		if(window) {
			vec2 slope = vec2(-dot(VIEW,TANGENT),dot(VIEW,BINORMAL))/max(.18,dot(VIEW,NORMAL));
			vec3 room = vec3(.21);
			if(detail>0.) room = mix(room,room_plate(pane,slope*vec2(.29,.354),id),detail);
			float shade = .41+.59*smoothstep(.0,.18,pane.y);
			float on = smoothstep(.31,.72,fract(id*.633+.27+seed*.46));
			if(world.y<5.8) on = max(.68,on);
			vec3 tint = mix(vec3(.716,.861,.97),vec3(1.,.699,.407),on);
			float energy = night ? mix(.058,1.62,on)*(.81+.31*seed) : .34+.13*seed;
			float seal = smoothstep(.018,.123,min(pane.x,1.-pane.x));
			float dust = (1.-seal)*(.1+.94*patina.b);
			rough += dust*.43;
			albedo += dust*vec3(.062,.058,.053);
			glow += tint*room*shade*energy*(1.-fresnel);
		}
	} else if(kind==3.) {
		glow = base*(night ? 1.41 : .46);
		rough = .29;
	} else if(kind==30.) {
		// Real high-to-low Cycles bake. The metal leaf follows the carved
		// edges and the flat lacquer is a separate dielectric response.
		vec4 carving = texture(relief,UV.y>=8. ? metres : pane);
		float gilt = carving.a;
		albedo = mix(base*.66,vec3(.64,.35,.111),gilt);
		bump.xy = mix(vec2(.5),carving.xy,.78*detail);
		cavity *= carving.b;
		metal = .82*gilt;
		rough = .51-.21*gilt;
	} else if(kind==8.) {
		float chased = texture(inlay,metres*.34).r;
		float raised = smoothstep(.29,.73,chased);
		albedo = mix(base*.62,vec3(.55,.294,.079),raised);
		metal = .12+.62*raised;
		rough = .61-.27*raised;
		cavity *= .76+.24*chased;
	} else {
		float layer = 3.;
		if(kind==9.) layer = 0.;
		if(kind==28.) layer = 1.;
		if(kind==29. || kind==10.) layer = 2.;
		if(kind==7. || kind==5.) layer = 4.;
		if(kind==27.) layer = 5.;
		if(kind==1. || kind==31.) layer = 6.;
		vec3 uv = vec3(metres/repeat_metres(layer),layer);
		vec3 ref = layer==0. ? vec3(.151,.136,.13) : layer==1. ? vec3(.611,.565,.475) :
			layer==2. ? vec3(.278,.25,.202) : layer==3. ? vec3(.407,.386,.354) :
			layer==4. ? vec3(.162,.036,.008) : layer==5. ? vec3(.128,.116,.075) : vec3(.69);
		// Dense brick and timber, thin glaze on tile ends, brushed frames.
		float wood = float(layer==4.);
		if(detail>0.) {
			vec4 photo = texture(plate,uv);
			vec3 finish = texture(finish_map,uv).rgb;
			vec3 colour = clamp(photo.rgb/ref,vec3(.11),vec3(2.15));
			if(layer==4.) colour = vec3(dot(colour,vec3(.61,.32,.07)));
			albedo *= mix(vec3(1.),colour,detail*(kind==5. ? .53 : .94));
			// Use the scanned fibres in the same metric charts on the
			// arcade and behind its lacquer. Smooth only the sealed finish.
			bump.xy += (finish.xy-.5)*(.91-.23*wood)*close_view;
			if (wood>.5) {
				float join = smoothstep(.1,.34,1.-photo.a);
				albedo *= mix(vec3(1.),vec3(.69,.61,.55),join*detail);
				cavity *= 1.-.16*join*detail;
			}
			cavity *= mix(1.,photo.a,detail);
			rough = mix(rough,finish.b,detail);
		}
		if(layer==6.) {
			float coated = smoothstep(.04,.15,max(base.g,base.b)-base.r);
			metal = kind==31. ? .82 : mix(.54,.15,coated);
			rough = .199+rough*.51;
		} else if(layer==1. || layer==5.) {
			rough = .116+rough*(layer==1. ? .38 : .55);
		} else if(layer==4.) {
			rough = kind==5. ? .164+rough*.21 : .39+rough*.46;
		} else if(kind==10.) rough = .93;
	}
	// Narrow splash line on the plinth. Eaves stay drier on the underside.
	float stain = (1.-smoothstep(-.08,.51,world.y+.11*(cavity-.71)))*detail;
	albedo *= mix(vec3(1.),vec3(.59,.643,.597),stain);
	float wet = retained_film()*mix(.055,.81,smoothstep(-.6,.82,outward.y));
	if(kind==7. || kind==9. || kind==29.) wet *= .48+.29*(1.-cavity);
	ALBEDO = min(vec3(.83),albedo)*(1.-.21*wet);
	NORMAL_MAP = bump;
	AO = cavity;
	AO_LIGHT_AFFECT = .49;
	ROUGHNESS = mix(clamp(rough,.075,.94),max(.071,rough*.39),wet);
	METALLIC = metal;
	EMISSION = glow;
}
