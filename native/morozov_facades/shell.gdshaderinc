#include "res://native/urban_art/apertures.gdshaderinc"
#include "atlas.gdshaderinc"
#include "glazing.gdshaderinc"
uniform sampler2D masonry_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D masonry_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D masonry_arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cladding_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cladding_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D cladding_arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D joinery_diffuse : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bay_ao : filter_linear_mipmap, repeat_disable;
uniform sampler2D precast : filter_linear_mipmap, repeat_disable;
varying flat vec4 parcel;
varying flat vec4 dimensions;
varying vec2 run_m;

// Start at the rear corner and run around the perimeter. Rounding to an
// integer number of courses brings both ends back to the same texel.
void winter_vertex(mat4 model, vec3 v, vec3 n, vec3 along, vec4 colour, out vec4 params, out vec4 dims, out vec2 local_m) {
	int code = int(round(colour.a*255.));
	vec3 size = vec3(length(model[0].xyz),length(model[1].xyz),length(model[2].xyz));
	float offset = n.x>.5 ? size.x : n.z<-.5 ? size.x+size.z : n.x<-.5 ? 2.*size.x+size.z : 0.;
	float seed = lot_noise(vec3(round(model[3].xz),float(code)));
	// Same rotation as CityFronts.decorate. 0/1 are the two street
	// elevations and 2/3 are the service court. Never use world signs.
	vec2 lot = model[3].xz - 100.*round(model[3].xz*.01);
	int turn = lot.y<0. ? (lot.x<0. ? 0 : 3) : (lot.x<0. ? 1 : 2);
	int cardinal = n.z>.5 ? 0 : n.x>.5 ? 1 : n.z<-.5 ? 2 : 3;
	int side = (cardinal-turn+4)&3;
	ivec2 cell = ivec2(round(model[3].xz*.01));
	int layout_id = (cell.x+3*cell.y+int(lot.x>0.)+2*int(lot.y<0.))&3;
	if (side>=2) layout_id = code&1;
	params = vec4(float(code>>5),float((code>>2)&7),float(layout_id+4*side+16*(code&1)),seed);
	dims = vec4(2.*(size.x+size.z),size.y,model[3].y-.5*size.y,
		abs(n.x)>.5 ? size.z : size.x);
	local_m = vec2(offset + (dot(v,along)+.5)*dims.w,(v.y+.5)*size.y);
}

#include "res://native/urban_art/sky.gdshaderinc"
struct Front {
	vec3 colour;
	vec3 emission;
	vec3 normal;
	float rough;
	float metal;
	float ao;
};

Front winter_wall(vec3 eye, float incidence, float depth) {
	int area = int(parcel.x);
	int id = int(parcel.y);
	bool factory = area==2 || area==3 || area==6 || area==7;
	bool recent = area==4 || area==5 || area==7;
	bool deck = id==5 || id==6;
	bool panel = id==0 || id==3 || id==4;
	bool setback = dimensions.z>1.;
	int face = (int(parcel.z)>>2)&3;
	int yard = int(parcel.z)>>4;
	int scheme = int(parcel.z)&3;
	int variant = (scheme+face)&3;
	bool street = face<2 && !setback;
	float night = after_dark ? 1. : 0.;
	float wear = (recent ? .22 : .83) * (.73+.41*parcel.w);
	if (id==2) wear = max(wear,.87);
	float near = 1.-smoothstep(32.,85.,depth);
	// Choose the physical facing before the fetch, so even at a
	// material change the surface uses one set of colour/normal/ARM.
	bool civic = area==4 || area==5;
	float apron = abs(fract(bays.y+.5)-.5)*3.15;
	bool belt = civic ? apron<.48 : factory ? world.y<1.26 : area==1 ? (world.y<3.07 || variant==0 || variant==3) :
		(int(floor(bays.x))==2+(street ? variant&1 : yard) && apron<.48);
	belt = belt && !setback && abs(facing.y)<.6;
	if (belt) {
		id = civic ? 4 : factory ? 3 : area==1 ? 1 : 0;
		deck = false;
	}
	float span = id==0 ? 4. : id==1 ? 3. : id==2 ? 1.85 : id==3 ? 2.1023 :
		id==4 ? 2.105 : id==7 ? 1.90 : 2.;
	// Offset masonry at existing floor breaks, never through a window.
	float bond = (id==1 || id==7) ? .5*mod(floor(bays.y),2.) : 0.;
	vec2 st = vec2(run_m.x * round(dimensions.x/span)/dimensions.x + parcel.w+bond,
		-(run_m.y+dimensions.z) / span);
	// Differentiate metres before changing scan scale at the drip edge.
	vec2 per_m = vec2(round(dimensions.x/span)/dimensions.x,-1./span);
	vec2 dx_bed = dFdx(run_m)/2.1023;
	vec2 dy_bed = dFdy(run_m)/2.1023;
	PlateUV addr = plate_grad(st,id,dFdx(run_m)*per_m,dFdy(run_m)*per_m);
	vec3 photo = id<4 ? plate_colour(masonry_diffuse,addr) : plate_colour(cladding_diffuse,addr);
	vec3 arm = vec3(1.,deck ? .45 : .83,0.);
	vec3 normal = vec3(.5,.5,1.);
	if (near>0.) {
		if (id<4) {
			normal = plate_detail(masonry_nor_gl,addr);
			arm = plate_detail(masonry_arm,addr);
		} else {
			normal = plate_detail(cladding_nor_gl,addr);
			arm = plate_detail(cladding_arm,addr);
		}
	}
	// Retain the hue of masonry and the luminance of factory paint. Even
	// warm and cold repaints share mortar, grain and wear in their own UVs.
	vec3 paint = tint.rgb*tint.rgb;
	float luma = dot(photo,vec3(.27,.60,.13));
	vec3 colour = mix(photo,paint*(.23+2.25*luma),.55);
	if (id==0) colour = (.08+.98*photo+vec3(.33*luma))*paint;
	if (id==1) colour = photo*(.45+paint*1.07);
	if (id==2) colour = mix(photo,paint*luma*1.23,.31);
	if (id==3) colour = photo*(.61+1.54*paint);
	if (id==4) colour = paint*min(vec3(1.45),vec3(.15+4.45*luma));
	if (id==5) colour = paint*(.14+4.1*photo.r);
	if (id==6) colour = paint*(.1+3.78*luma);
	if (id==7) colour = mix(photo,paint*luma*1.87,.54);
	if (belt) {
		if (civic) colour = photo*mix(vec3(.28,.45,.56),vec3(.93,.81,.63),step(.52,parcel.w));
		else if (factory) colour = photo*vec3(.56,.53,.48);
		else if (area==1) colour = photo*vec3(.88,.66,.51);
		else colour = photo*paint*.84;
		arm.g = max(.51,arm.g);
	}
	Front surface = Front(colour,vec3(0.),mix(vec3(.5,.5,1.),normal,near*(1.-addr.mean)),
		(deck ? clamp(arm.g,.32,.9) : clamp(arm.g,.70,.90)),deck ? mix(.12,.56,arm.b) : 0.,mix(1.,arm.r,near));
	if (abs(facing.y)>.6) {
		surface.colour = facing.y>0. ? vec3(.67,.76,.83) : colour*.75;
		surface.normal = vec3(.5,.5,1.);
		surface.rough = .88;
		surface.metal = 0.;
		return surface;
	}
	vec2 bay = bays;
	if (setback) bay.y = run_m.y*.25;
	vec2 uv = fract(bay);
	vec2 px = clamp(fwidth(bay),vec2(.00015),vec2(.48));
	vec2 footprint = max(fwidth(run_m),vec2(.0005));
	float pitch = dimensions.w/((dimensions.w<14.5) ? max(2.,round(dimensions.w/1.7)) : 6.);
	vec2 bay_m = vec2(pitch,setback ? 4. : 3.15);
	float room = lot_noise(vec3(floor(bay),floor(plane*2.)));
	float run_seed = lot_noise(vec3(floor(bay.x),floor(plane),parcel.w));
	float face_seed = fract(plane*.127+parcel.w);
	float floor_seed = lot_noise(vec3(floor(bay.y),parcel.w,face_seed));
	float visible = (1.-smoothstep(145.,229.,depth))*(1.-smoothstep(.11,.37,px.x));
	int column = int(floor(bay.x));
	int row = int(floor(bay.y));
	bool loading = street && factory && row<2 && (column==2 || column==3);
	int entrance = street ? (variant&1) : yard;
	bool entry = !loading && !setback && row==0 && column==2+entrance;
	bool balcony = (area==0 && row>0 && !setback) && (street && row<4 ?
		(column==1 || column==4) : column==(((face+yard)&1)==0 ? 4 : 1));
	balcony = balcony || (area==1 && street && row>0 && row<4 && variant==1 && column==1);
	if (street && (area==4 || area==5) && row>=(area==5 ? 1 : 2)) {
		balcony = column==(((face+yard)&1)==0 ? 4 : 1);
	}
	vec2 local = (uv-vec2(.5,.51))*bay_m;
	vec2 opening_ratio = northern_opening(area,variant,row,column,!street);
	if (balcony || entry || loading) opening_ratio = vec2(.33,.275);
	vec2 opening = opening_ratio*bay_m;
	vec2 delta = abs(local)-opening;
	float border = max(delta.x,delta.y);
	float w = max(footprint.x,footprint.y);
	float outside = smoothstep(-.018-w*.5,.018+w*.5,border);
	// Service joints on the actual 3.15 m storeys and jamb axes. No
	// artificial horizontal lines through brick or corrugated sheets.
	vec2 edges = min(uv,1.-uv)*bay_m;
	float joint = max(joint_coverage(edges.x,panel ? .019 : .012,footprint.x),
		joint_coverage(edges.y,panel ? .022 : .014,footprint.y));
	// The precast bake already carries lip occlusion. Reserve the deepest
	// seam for exposed metal instead of multiplying three dark panel lines.
	float joint_shade = (panel ? .32 : deck ? .36 : .0)*joint;
	float course = (panel ? .84+.19*room : 1.)*(1.+night*(factory ? .11 : .32));
	if ((panel || civic) && !setback && !entry && !loading && near>0.) {
		// Receiver is one physical 3.33 x 3.15 m bay. The reversed image
		// Y is a texture-address conversion, the bake uses +Y up.
		vec3 form = textureGrad(precast,vec2(uv.x,1.-uv.y),dFdx(bay)*vec2(1.,-1.),dFdy(bay)*vec2(1.,-1.)).rgb;
		float strength = near*(1.-smoothstep(.033,.17,w));
		surface.normal.xy += (form.xy-.5)*strength*.87;
		surface.ao *= mix(1.,form.z,strength);
		course *= mix(1.,.51+.49*form.z,strength);
		float seal = 1.-smoothstep(.016,.043+w,min(edges.x,edges.y));
		float flashing = 1.-smoothstep(.026,.055+w,abs(edges.y-.096));
		course *= 1.-.29*seal;
		surface.colour = mix(surface.colour,vec3(.39,.432,.45),flashing*.33);
		surface.ao *= 1.-.29*seal;
	}
	// Cast panel lips catch raking light on the outer edge and darken
	// inside the seal. Attenuate the slope before a lip becomes subpixel.
	if (panel || deck) {
		vec2 bevel = smoothstep(vec2(.008),vec2(.027),edges)
			*(1.-smoothstep(vec2(.033),vec2(.078),edges));
		bevel *= sign(uv-.5)*(1.-smoothstep(vec2(.025),vec2(.104),footprint));
		surface.normal.xy = clamp(surface.normal.xy+bevel*near*.28,vec2(.04),vec2(.96));
		course *= 1.-.17*max(bevel.x,bevel.y);
	}
	// Dark recess behind each projecting balcony and an uneven shadow
	// beneath the roof flashing. Both remain in the shell after trim LOD.
	float crown = 1.-smoothstep(.0,.48,dimensions.y-run_m.y);
	float awning = balcony ? (1.-smoothstep(.0,.86,uv.y)) : 0.;
	course *= 1.-.24*crown-.34*awning;
	surface.ao *= 1.-.37*crown-.41*awning;
	surface.colour *= course*(1.-joint_shade);
	if (area==5 || area==4) {
		// Weathered precast reflects more of the sky than the dark
		// window reveals. Leave the glazing out of this diffuse lift.
		surface.colour = mix(surface.colour,vec3(.44,.457,.469),(.12+.11*room)*night);
	}
	surface.ao *= 1.-.42*joint_shade;
	// Weathering has a physical origin: capillary rise, runoff at sill
	// corners, deposits at imperfect joints and softer wash near drains.
	if (near>0.) {
		vec2 macro = vec2(run_m.x*.19+parcel.w,-world.y*.087);
		vec3 grit = plate_colour(masonry_diffuse,plate_uv(macro,2));
		float patch = clamp(grit.g*2.45+.22*grit.r,0.,1.);
		float chimney = abs(local.x-(run_seed>.5 ? 1. : -1.)*(opening.x-.07));
		float taper = .045+.16*patch+.09*run_seed;
		float streak = (1.-smoothstep(.0,taper+w,chimney)) * smoothstep(.14,.25,-local.y/bay_m.y);
		streak *= (.4+.53*run_seed)*(.46+.54*patch)*smoothstep(-.54,-.31,local.y/bay_m.y);
		float leak = (1.-smoothstep(.0,.45,edges.x))*max(.0,.85-patch)*(.25+.75*room);
		float base = (1.-smoothstep(.05,1.02+.84*patch,world.y))*(.45+.51*run_seed);
		float salt = (1.-smoothstep(.06,.37,abs(world.y-.71-.77*patch)))*(.17+.83*patch);
		salt += .37*leak+.13*smoothstep(.51,.83,patch);
		float soot = (base*.83+streak*.92+leak*.66)*wear*near;
		float damp = (1.-smoothstep(.04,.23+.34*patch,world.y))*near;
		surface.colour *= 1.-damp*vec3(.28,.34,.4);
		surface.normal.xy = clamp(.5+(surface.normal.xy-.5)*(1.+near*.28),vec2(.03),vec2(.97));
		surface.colour *= 1.-vec3(.72,.87,.91)*min(.91,soot);
		if (!deck) surface.colour = mix(surface.colour,vec3(.69,.65,.53),salt*wear*near*.22);
		surface.rough = mix(surface.rough,.92,min(1.,soot+salt*.24*wear*near));
		// Freeze-thaw loss along damp joints. The rotated plaster plate
		// breaks up repetition without another atlas or random pixels.
		vec2 diag = mat2(vec2(.8,.6),vec2(-.6,.8))*run_m;
		vec3 pores = plate_colour(masonry_diffuse,plate_uv(diag*.73+parcel.w,2));
		float chips = (1.-smoothstep(.105,.238,pores.g+.083*patch)) * wear * near;
		// Replacement panels follow the precast joints. The old seal is left
		// visible, and the capillary line follows the photo's own porosity.
		if (panel && !deck && !setback) {
			float repair = smoothstep(.72,.87,room)*outside*near*(1.-joint);
			float wash = smoothstep(.16,.53,patch+.45*pores.b);
			surface.colour = mix(surface.colour,surface.colour*vec3(.81,.93,1.02)+vec3(.022,.025,.018),repair);
			float seep = (1.-smoothstep(.015,.098+w,abs(edges.x-.072)))*wash;
			surface.rough = mix(surface.rough,.67,repair*.54);
			surface.colour *= 1.-.17*seep*outside*near;
		}
		float broken_edge = min(1.,base+.72*leak+.65*streak+joint);
		float loss = chips*broken_edge;
		// Chipped render exposes a different scanned substrate. Derive the
		// breakup from the existing scan, independent of window and room state.
		if (!deck && !setback && world.y<2.1) {
			float stone = (1.-smoothstep(.57,.86,world.y+.31*(patch-.5)))*outside;
			float exposed = near*max(.86*stone,loss*.76);
			vec2 bed = vec2(run_m.x,-world.y)/2.1023+vec2(parcel.w,.17);
			PlateUV plinth = plate_grad(bed,3,vec2(dx_bed.x,-dx_bed.y),vec2(dy_bed.x,-dy_bed.y));
			vec3 slab = plate_colour(masonry_diffuse,plinth);
			vec3 grain = plate_detail(masonry_nor_gl,plinth);
			vec3 occlusion = plate_detail(masonry_arm,plinth);
			surface.colour = mix(surface.colour,slab*vec3(.53,.51,.49)*(.78+.35*patch),exposed);
			surface.normal.xy = mix(surface.normal.xy,grain.xy,exposed*(1.-plinth.mean));
			surface.rough = mix(surface.rough,clamp(occlusion.g,.70,.90),exposed);
			surface.ao *= mix(1.,occlusion.r,exposed);
		}
		float chalk = near*smoothstep(.26,.63,patch)*(.09+.16*floor_seed);
		surface.colour = mix(surface.colour,vec3(.51,.463,.39),chalk*wear);
		surface.colour = mix(surface.colour,deck ? vec3(.186,.069,.034) : pores*.72,loss);
		float rime = frost*near*smoothstep(.29,.62,pores.r+.22*patch)
				* (1.-smoothstep(.02,.29+w,abs(local.y+opening.y))) * outside;
		surface.colour = mix(surface.colour,vec3(.67,.746,.81),.57*rime);
		surface.rough = mix(surface.rough,.91,max(rime,loss));
		surface.rough = mix(surface.rough,.43+.146*arm.g,damp*(1.-.71*frost));
		surface.metal *= 1.-max(loss,rime);
		surface.ao *= (1.-.31*soot)*(1.-.27*loss);
	}
	// A panel replacement covers a continuous run of bays. Follow the
	// cast slab grid rather than changing paint at arbitrary texels.
	if ((panel || deck) && !belt && !setback) {
		float repair = step(.742,lot_noise(vec3(floor(bay.x*.5),floor(bay.y*.5),parcel.w+2.)));
		vec3 primer = deck ? vec3(.67,.83,.91) : vec3(1.17,1.11,.996);
		surface.colour *= mix(vec3(1.),primer,wear*repair);
		surface.rough = mix(surface.rough,deck ? .36 : .78,.64*repair);
	}
	// Seal cavities, stone cheeks and the upturned lip of a projecting sill.
	// Their shadows follow the same opening used by the parallax pane.
	float resolution = near*(1.-smoothstep(.025,.132,w));
	vec2 cheek = smoothstep(vec2(.0),vec2(.017),delta)*
		(1.-smoothstep(vec2(.035),vec2(.078),delta));
	float jamb = max(cheek.x,cheek.y)*(1.-smoothstep(.043,.084,border))*resolution;
	surface.normal.xy = clamp(surface.normal.xy-.33*sign(local)*cheek*jamb,vec2(.035),vec2(.965));
	float below = -local.y-opening.y;
	float drip_edge = (1.-smoothstep(.0,.24,below))*smoothstep(-.02,.043,below)
		*(1.-smoothstep(.024,.13,delta.x))*near;
	surface.ao *= 1.-.35*jamb-.41*drip_edge;
	surface.colour *= 1.-.29*drip_edge;
	// Plinth and underside of projecting flashings persist in the shell.
	// Contact darkening at the foot, below the snow-stained sill band.
	float base_contact = 1.-smoothstep(.0,.49,world.y);
	surface.colour *= (.66+.34*smoothstep(.02,2.4,world.y))*(1.-.28*base_contact);
	surface.ao *= 1.-.58*base_contact;
	surface.colour *= 1.-.29*(1.-smoothstep(.0,.17,edges.y))*near;
	float rim = joint_coverage(abs(border-.041),.057,w);
	vec3 sash = (factory || area==5) ? vec3(.107,.139,.154) : mix(vec3(.42,.38,.29),vec3(.69,.69,.62),room);
	surface.colour = mix(surface.colour,sash,.67*rim);
	surface.rough = mix(surface.rough,.32+.16*arm.g,rim*resolution);
	surface.colour *= 1.-.51*near*(1.-smoothstep(.02,.16,abs(border)));
	// Contact is baked on a separate, uniquely unwrapped Cycles receiver.
	// The 16 px bake margin isolates the four fields through mip 4.
	if (near>0. && !setback) {
		vec2 tile = vec2((balcony || entry) ? .5 : 0.,(factory || entry) ? .5 : 0.);
		vec2 coord = tile + .015625 + .46875*vec2(uv.x,1.-uv.y);
		float occ = textureLod(bay_ao,coord,clamp(log2(max(px.x,px.y)*480.),.0,4.)).r;
		float contact = (1.-occ)*near;
		surface.colour *= 1.-.60*contact;
		surface.ao *= 1.-.69*contact;
	}
	if (border<.02+w && visible>0. && !loading && !entry) {
		vec2 direction = vec2(dot(cross(vec3(0.,1.,0.),facing),eye),eye.y)/max(.21,incidence);
		vec2 point = local - direction*((area==1 ? .258 : (factory ? .194 : .216))*near);
		vec2 inside = abs(point)-opening+vec2(.064);
		float seal = max(inside.x,inside.y);
		float pane = 1.-smoothstep(-.01-w*.5,.01+w*.5,seal);
		vec2 q = point/(2.*opening)+.5;
		float crossbar = area==5 ? .74 : factory ? .5 : .69;
		float split = (room<.43) ? .36 : .64;
		float vertical = abs(q.x-split);
		if (factory || area==5) vertical = abs(fract(q.x*3.+.5)-.5)/3.;
		float bar = max(joint_coverage(vertical*2.*opening.x,factory ? .024 : .035,footprint.x),
			joint_coverage(abs(q.y-crossbar)*2.*opening.y,.026,footprint.y));
		vec3 reveal = sash*(.32+.28*smoothstep(-.2,.03,seal))*(.7+.3*room);
		vec3 ray = reflect(-eye,facing);
		ray.y += .023*(room-.5)+.011*(step(split,q.x)-.5);
		float grazing = pow(1.-clamp(incidence,0.,1.),3.);
		float stains = 0.;
		if (near>0.) stains = textureLod(water_spots,run_m*.73,clamp(log2(w*740.),0.,8.)).r*near;
		vec3 reflected = winter_reflection(ray,night,clamp(log2(w*29.)+stains*.65,.55,4.7));
		vec3 glass = mix(vec3(.014,.033,.053),reflected,.43+.37*grazing);
		glass *= (.67+.34*room)*(.90+.43*stains);
		vec2 curtain_uv = q-.14*direction*near;
		float curtain = 1.-smoothstep(.0,.052,min(curtain_uv.x-.04-.32*room,.89-.14*run_seed-curtain_uv.x));
		float folds = .72+.18*cos(45.*curtain_uv.x+room*33.)+.085*cos(83.*curtain_uv.x);
		float blind = 1.-smoothstep(.48,.51,fract((curtain_uv.y+.1)*19.));
		float obscured = (room>.81 && !factory) ? 1.-smoothstep(.28,.32,1.-curtain_uv.y) : 0.;
		float fabric = mix(1.,folds,curtain*near);
		fabric *= 1.-obscured*(.34+.29*blind)*near;
		float edge = 1.-smoothstep(-.23,-.035,seal);
		// Neighbouring bays share a flat. Individual blinds and tasks may differ.
		float home = lot_noise(vec3(floor(bay.x*.5),floor(bay.y),floor(plane*2.)+17.));
		float occupied = mix(room,home,factory ? .22 : .58);
		// Occupancy clusters by flat. Gallery and factory shifts have a
		// different rhythm from the small flats of the northern blocks.
		occupied += (area==5 ? .078 : area==7 ? -.11 : .0)*(floor_seed+.35);
		if (balcony) occupied -= .052;
		float cutoff = factory ? .73 : (area==0 ? .707 : .644);
		float lit = step(cutoff+(1.-night)*.175,occupied);
		if (street && row==0 && !factory) lit = max(lit,area==1 ? 1. : step(.31,run_seed));
		vec3 lamp = mix(vec3(1.,.53,.216),vec3(.65,.83,1.),step(.85,fract(7.13*room+floor_seed)));
		if (factory) {
			vec2 glazing = vec2(.025,.52) + vec2(.42,.215)*clamp(q,vec2(0.),vec2(1.));
			glazing.x += .476*step(.5,run_seed);
			glazing.y += .234*step(.5,room);
			vec3 sheet = textureLod(joinery_diffuse,vec2(.515625)+.46875*glazing,clamp(log2(w*240.),.0,4.)).rgb;
			glass = mix(glass,sheet*1.36,.39*near);
			lamp = mix(vec3(.61,.9,1.),vec3(1.,.69,.32),step(.5,run_seed));
			fabric = .68+.32*smoothstep(.0,.26,sheet.r);
		} else {
			glass = mix(glass,vec3(.195,.18,.159)*folds,near*curtain*.24*(1.-grazing));
		}
		vec3 inside_light = vec3(.64);
		if (near>.001 && pane>0. && bar<1.) {
			vec3 interior = interior_at(q,direction,street && row==0 ? -room : room+floor_seed,w,near);
			float drape = clamp(curtain*.77+obscured*.52,.0,.93);
			if (street && row==0 && area==1) drape *= .24;
			float shut = smoothstep(.65,.96,home)*smoothstep(.42,.71,room);
			drape = max(drape,shut*curtain);
			vec3 linen = mix(vec3(.41,.488,.497),vec3(.635,.491,.347),run_seed);
			vec3 transmission = mix(vec3(.059)+1.83*interior,linen*folds,drape);
			transmission *= .68+.42*smoothstep(.0,.43,q.y);
			inside_light = mix(inside_light,transmission,near*(1.-.56*grazing));
			glass = mix(glass,interior*vec3(.32,.35,.40),near*(1.-grazing)*(.31-.18*night));
		}
		float opening_mask = visible*(1.-outside);
		float clear = pane*(1.-bar);
		vec3 frame = mix(reveal,sash,bar*pane);
		surface.colour = mix(surface.colour,mix(frame,glass,clear),opening_mask);
		surface.emission = lamp*lit*inside_light*(.31+night*1.22)*(.59+.41*fract(room*43.1))*fabric*(.52+.48*edge)*opening_mask*clear;
		surface.emission += reflected*(.107+.15*grazing)*opening_mask*clear;
		surface.normal = mix(surface.normal,vec3(.5,.5,1.),opening_mask);
		surface.rough = mix(surface.rough,mix(.55,.142+.29*stains,clear),opening_mask);
		surface.metal *= 1.-opening_mask;
		surface.ao *= 1.-.43*near*opening_mask*(1.-edge);
	}
	if (visible<1. && !entry && !loading && abs(facing.y)<.6) {
		vec2 run = urban_bands(bay,px,opening_ratio);
		float amount = (1.-visible)*run.x;
		vec3 film = factory ? vec3(.083,.116,.127) : vec3(.065,.107,.144);
		float tenants = lot_noise(vec3(floor(bay.x*.5),floor(bay.y),floor(plane)));
		surface.colour = mix(surface.colour,film*(.78+.42*room),amount);
		surface.emission += mix(vec3(.79,.54,.31),vec3(.48,.63,.78),step(.69,tenants))
			*amount*night*step(factory ? .78 : .69,tenants)*.28;
		surface.rough = mix(surface.rough,.29,amount);
	}
	// Continuous backing under the opaque door, sill and pier meshes.
	// Reuse the exact axes of front.gd as their depth approaches zero.
	if (loading || entry) {
		float half_width = loading ? (area==7 ? 3.09 : 2.855) : (area==4 || area==5 ? 1.38 : 1.19);
		float top = loading ? (area==7 ? 5.64 : area==3 ? 5.16 : 4.88) : 2.69;
		float x = loading ? (bay.x-3.)*20./6. : local.x*20./(6.*pitch);
		float over = max(abs(x)-half_width,run_m.y-top);
		vec3 enamel = mix(paint,area==6 ? vec3(.26,.093,.042) : vec3(.053,.108,.132),.71);
		float pane = 1.-smoothstep(.29,.33+w,abs(run_m.y-top+.78));
		float mullion = joint_coverage(abs(x),.056,footprint.x);
		float rib = abs(fract(run_m.y*3.2)-.5);
		vec3 steel = enamel*(.77+.17*smoothstep(.0,.13+footprint.y,rib));
		steel = mix(steel,vec3(.065,.102,.13),pane);
		steel *= 1.-.53*mullion;
		float coverage = 1.-smoothstep(-.04-w,.04+w,over);
		surface.colour = mix(surface.colour,steel,coverage);
		surface.normal = mix(surface.normal,vec3(.5,.5,1.),coverage);
		surface.rough = mix(surface.rough,.52,coverage);
		surface.metal = mix(surface.metal,.24,coverage);
		surface.colour *= 1.-.44*(1.-smoothstep(.0,.22,abs(over)));
	}
	if (balcony) {
		float span_m = abs(uv.x-.5)*20./6.;
		float rail = 1.-smoothstep(.047,.075+w,abs(uv.y*3.15-1.15));
		float front = smoothstep(.0,.17,uv.y*3.15)*(1.-smoothstep(1.03,1.09+w,uv.y*3.15));
		float mask = (1.-smoothstep(1.33,1.4+w,span_m))*max(rail,front);
		vec3 panel_colour = (variant&1)==0 ? vec3(.163,.101,.074) : vec3(.073,.153,.171);
		if (variant==2) panel_colour = vec3(.094,.154,.226);
		surface.colour = mix(surface.colour,mix(panel_colour,vec3(.62,.69,.72),rail),mask);
		surface.emission *= 1.-mask;
		surface.ao *= 1.-.21*mask;
	}
	if (factory && !setback && !loading) {
		float pilaster = 1.-smoothstep(.182,.229+w,edges.x*20./(pitch*6.));
		float flange = joint_coverage(abs(edges.x*20./(pitch*6.)-.166),.027,footprint.x);
		vec3 pier = mix(vec3(.089,.126,.132),paint,.41)*(.61+.52*arm.r+.22*flange);
		surface.colour = mix(surface.colour,pier,pilaster*.78);
		surface.colour *= 1.-.55*flange;
		surface.normal.x = mix(surface.normal.x,.5+.34*sign(local.x),flange*near);
	}
	// Repointed full bays, splashback along the footing and two narrow
	// runoff fans below each sill. Respect openings and the scanned relief.
	if (!setback && !loading && !entry && depth<116.) {
		float exposed=outside*(1.-smoothstep(65.,116.,depth));
		float patch=step(.81,room)*exposed*(1.-smoothstep(.0,.15,w));
		float drip=1.-smoothstep(.03,.13+w,abs(abs(local.x)-opening.x*.9));
		float trail=drip*smoothstep(-1.59,-.75,local.y)*step(local.y,-opening.y)*wear;
		float splash=1.-smoothstep(.18,.65+.45*room,run_m.y);
		float mortar=exposed*min(.81,splash*.69+trail*.55);
		surface.colour=mix(surface.colour,surface.colour*vec3(1.24,1.14,.98),patch);
		surface.colour*=vec3(1.)-mortar*vec3(.47,.54,.59);
		surface.rough=mix(surface.rough,.84-.19*splash,max(patch*.59,mortar));
		surface.ao*=1.-.13*mortar;
	}
	return surface;
}
