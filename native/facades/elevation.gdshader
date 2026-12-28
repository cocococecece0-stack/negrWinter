shader_type spatial;
#include "res://native/facades/plan.gdshaderinc"
#include "res://native/facades/surfaces.gdshaderinc"

void fragment() {
	float distance_m = length(VERTEX);
	float detail = 1.-smoothstep(35.,86.,distance_m);
	float relief = 1.-smoothstep(17.,46.,distance_m);
	vec2 pixel = clamp(fwidth(bay)*.58,vec2(.001),vec2(.22));
	vec2 phase = fract(bay);
	vec2 d = phase-vec2(.5,.536);
	vec2 offset = vec2(dot(-VIEW,TANGENT),dot(VIEW,BINORMAL))/max(.16,dot(VIEW,NORMAL));
	vec2 id = residents(floor(bay),facing_id);
	vec3 mean = district_colour(plan,lot);
	vec3 base = mean;
	vec3 normal = vec3(.5,.5,1.);
	vec3 glow = vec3(0.);
	float rough = .71;
	float metal = 0.;
	float ao = 1.;
	// Brick warehouse, porcelain, lime render, stone courses. Large scale
	// colour comes from the building, relief from the per-metre photographs.
	float layer = (plan==2. || plan==3.) ? 0. : plan==1. ? 1. : plan==5. ? 3. : 2.;
	bool roof = abs(outward.y)>.5;
	bool core = opening.x==0.;
	if (roof || core) {
		layer = core ? 6. : 3.;
		mean = core ? vec3(.09,.107,.116) : vec3(.138,.153,.149);
	} else if(world.y<.68) {
		layer = 3.;
		mean *= .57;
	}
	vec2 st = metres / repeat_metres(layer)+vec2(lot,0.);
	vec3 ref = layer==0. ? vec3(.151,.136,.13) : layer==1. ? vec3(.611,.565,.475) :
		layer==2. ? vec3(.278,.25,.202) : layer==3. ? vec3(.407,.386,.354) : vec3(.69);
	base = mean;
	if(detail>0.) {
		vec4 scan = texture(plate,vec3(st,layer));
		vec3 surface = texture(finish_map,vec3(st,layer)).rgb;
		base *= mix(vec3(1.),clamp(scan.rgb/ref,vec3(.14),vec3(1.85)),detail);
		rough = mix(rough,clamp(surface.b,.27,.92),detail);
		if(layer==1.) rough = rough*.52+.095;
		normal.xy += (surface.xy-.5)*relief*.81;
		ao = mix(1.,scan.a,detail);
	}
	if(core) {
		// The original 1.30 m service spine has vents instead of windows.
		float blades = 1.-smoothstep(.09,.43,abs(fract(metres.y*7.)-.5));
		float vents = smoothstep(.28,.32,phase.y)*(1.-smoothstep(.79,.84,phase.y));
		base *= 1.-(blades*.49+.26)*vents*detail;
		metal = .58;
		rough = .39;
	} else if(!roof) {
		vec2 edge = abs(d)-opening;
		// Shallow segmental heads on the red customs houses.
		if(plan==3. && d.y>0.) edge.y += max(0.,d.x*d.x-.01)*.88;
		vec2 mask = 1.-smoothstep(-pixel,pixel,edge);
		float aperture = mask.x*mask.y;
		float lip = max(edge.x*span.x,edge.y*span.y);
		float band = max(pixel.x*span.x,pixel.y*span.y);
		float frame = 1.-smoothstep(.065-band,.078+band,lip);
		float line = 1.-smoothstep(.024-band,.042+band,abs(lip-.065));
		float sill = (1.-smoothstep(.03-band,.081+band,abs(edge.y*span.y-.05)))*step(d.y,0.)*
			(1.-smoothstep(.06,.13,edge.x*span.x));
		// Water catches at mullions and runs down below the stone sill.
		float streak = exp(-abs(edge.x)*31.)*(1.-smoothstep(.0,.24,phase.y));
		float drip = smoothstep(.72,.99,phase.y)*exp(-abs(edge.x)*27.);
		base *= 1.-detail*(.28*streak+.19*drip);
		base *= mix(.63,1.,smoothstep(.05,3.,world.y));
		ao *= 1.-.27*(1.-smoothstep(.02,.18,abs(lip)))*detail;
		float course = 1.-smoothstep(.009,.021+pixel.y,abs(phase.y-.052));
		base *= 1.-.25*course;
		vec3 bronze = plan==4. || plan==3. ? vec3(.136,.061,.034) : vec3(.044,.063,.067);
		vec3 rim = mix(bronze,vec3(.35,.29,.191),line*.63);
		base = mix(base,rim,frame);
		base = mix(base,mean*1.19,sill);
		normal.xy += detail*.11*line*sign(d)*vec2(step(edge.y,edge.x),step(edge.x,edge.y));
		rough = mix(rough,.36,frame);
		metal = frame*.54;
		if(aperture>0.) {
			// Intersect a recessed plane. The near return occludes panes at
			// grazing incidence and the mullions stay at a fixed depth.
			vec2 pane = vec2(d.x,-d.y)/(2.*opening)+.5;
			vec2 depth = offset/(2.*opening*span);
			vec2 back = pane+depth*(plan==1. ? .076 : .19)*detail;
			vec2 inset = min(back,1.-back);
			vec2 aa = pixel/(2.*opening);
			vec2 inside = smoothstep(.019-aa,.021+aa,inset);
			float glazing = inside.x*inside.y;
			float panels = plan==2. || plan==4. ? 3. : 2.;
			float divider = abs(fract(back.x*panels+.5)-.5)/panels;
			float stiles = 1.-smoothstep(.011-aa.x,.016+aa.x,divider);
			float transom = 1.-smoothstep(.01-aa.y,.014+aa.y,abs(back.y-(plan==2. ? .48 : .245)));
			float bar = max(stiles,transom);
			float glass = glazing*(1.-bar);
			vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
			vec3 reflected = opposite(world,outward,ray,horizon,zenith);
			float grazing = 1.-clamp(dot(VIEW,NORMAL),0.,1.);
			float fresnel = .097+.82*pow(grazing,4.);
			vec3 tint = mix(vec3(.019,.043,.052),vec3(.033,.048,.054),id.y);
			vec3 light = lamp_tint(id.y);
			vec3 room = vec3(.32);
			float film = .107;
			if(detail>0.) {
				float tile = 8.+floor(7.99*fract(id.y*7.14+lot));
				room = mix(room,room_plate(back,depth*.84,tile),detail);
				// Roller shades sit just behind the mullions and catch light
				// even on an unoccupied floor. Collapse slats before aliasing.
				float blind = smoothstep(back.y-.009,back.y+.009,.6*fract(17.89*id.y)-.31);
				float slat = (1.-smoothstep(.003,.011,aa.y))*.084*cos(back.y*213.);
				room = mix(room,vec3(.253+slat)*(.43+.58*id.y),blind*detail);
				vec3 patina = texture(finish_map,vec3(metres/1.7,7.)).rgb;
				film = mix(film,clamp(.055+.17*patina.b,.068,.162),relief);
				normal.xy = mix(normal.xy,vec2(.5)+(patina.xy-.5)*.064*relief,glass);
			}
			float occupancy = family_hash(vec3(floor(bay*.5),lot+7.));
			float active = night ? id.x*mix(.63,1.49,occupancy) : .037+id.x*.054;
			float shade = .56+.44*smoothstep(.0,.22,inset.y);
			vec3 transmission = light*room*active*shade*(1.-fresnel);
			vec3 spec = reflected*(.134+fresnel)*(.9+.2*id.y);
			glow = aperture*glass*(spec+transmission);
			vec3 lining = mix(mean*.35,bronze*(.7+.49*bar),glazing);
			base = mix(base,mix(lining,tint*(.39+room),glass),aperture);
			rough = mix(rough,mix(.43,film,glass),aperture);
			metal = mix(metal,bar*glazing*.58,aperture);
			ao *= 1.-aperture*(1.-glass)*.22;
		}
	}
	float runoff = smoothstep(.61,.94,1.-ao+.76*family_hash(vec3(floor(bay.x),lot,plan)));
	float wet = rain*(roof ? .78 : mix(.14,.54,runoff));
	ALBEDO = min(base,vec3(.84))*(1.-wet*.19);
	NORMAL_MAP = normal;
	AO = ao;
	AO_LIGHT_AFFECT = .48;
	METALLIC = metal;
	ROUGHNESS = mix(rough,max(.082,rough*.48),wet);
	EMISSION = glow;
}
