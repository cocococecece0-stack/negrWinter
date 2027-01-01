shader_type spatial;
#include "res://native/environment/conditions.gdshaderinc"
#include "res://native/urban_art/apertures.gdshaderinc"
#include "bays.gdshaderinc"
#include "res://native/living/suite.gdshaderinc"
uniform sampler2D parcels : filter_nearest, repeat_disable;
uniform sampler2DArray suites : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D brick_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D brick_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_arm : filter_linear_mipmap, repeat_enable;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform float night;
uniform float wet;
uniform float echo_radius = -1.;
uniform bool reverse_echo = false;
varying vec3 world;
varying flat vec3 face;
varying flat vec4 parcel;
varying vec2 span;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face = NORMAL;
	BINORMAL = abs(face.y)>.5 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = cross(BINORMAL,face);
	vec3 dim = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	vec2 center = MODEL_MATRIX[3].xz-vec2(8000.,0.);
	vec2 block = round(center*.01);
	float axis = abs(face.x)>.5 ? dim.z : dim.x;
	float style = office_style(block,step(vec2(0.),center-100.*block));
	parcel = vec4(step(2.,block.x)+2.*step(2.,block.y),style,axis,lot_hash(floor(center)+face.xz));
	span = vec2(dot(VERTEX*dim,TANGENT)+.5*axis,world.y+.09);
	if (abs(face.y)>.5) span = vec2(world.x,-world.z);
}
// Project onto the next row of real plots across the street. The first
// estimate picks a parcel, the second uses its measured wall plane and roof.
// No second viewport, reflection atlas or copies of the moving scene.
vec3 neighbour(vec3 r, vec3 at, float mip) {
	vec3 sky = mix(horizon,zenith,smoothstep(-.08,.71,r.y));
	vec2 origin = at.xz-vec2(8000.,0.);
	vec2 n = face.xz;
	vec2 tangent = vec2(-n.y,n.x);
	float speed = max(.015,dot(n,r.xz));
	float plane = dot(origin,n);
	float row = floor((plane+50.)*.01)*100.;
	float adjacent = row+(plane>row ? 71. : 29.);
	float estimate = (adjacent-plane-10.)/speed;
	vec2 local = origin+r.xz*estimate+n*10.;
	vec2 tile = round(local*.01);
	vec2 corner = step(vec2(0.),local-100.*tile);
	ivec2 index = ivec2(vec2(30.)+2.*tile+corner);
	vec4 dim = texelFetch(parcels,clamp(index,ivec2(0),ivec2(61)),0);
	vec2 center = tile*100.+58.*corner-29.;
	float run = (dot(center-origin,n)-dot(abs(n),dim.xy))/speed;
	vec2 delta = origin+r.xz*run-center;
	float across = dot(delta,tangent);
	float height = at.y+r.y*run+.09;
	float width = max(.25,dot(abs(tangent),dim.xy));
	float cover = (1.-smoothstep(width-.07,width+.16,abs(across)))*step(dim.a,height)*(1.-smoothstep(dim.z-.4,dim.z+.21,height));
	cover *= step(.1,dim.z)*step(.1,run)*(1.-smoothstep(74.,139.,run));
	float panes = reflected_bays(tile,corner);
	vec2 q = vec2((.5+.5*across/width)*panes,height/3.15);
	vec2 edge = abs(fract(q)-.5);
	float trim = smoothstep(.39,.49,max(edge.x,edge.y));
	vec3 shell = sky*(.112+.14*trim)+tenancy(floor(q),lot_hash(center-n),night)*(.064+.46*night)*(1.-trim);
	return mix(sky,shell,cover*(1.-.49*mip))*(.26+.74*smoothstep(-.47,.07,r.y));
}
void fragment(){
	float moisture = world_film.y;
	int area = int(parcel.x);
	float seed = parcel.w;
	float distance_m = length(VERTEX);
	float lod = 1.-smoothstep(47.,114.,distance_m);
	bool masonry = area==1 || (area==0 && parcel.y==1.);
	bool lobby = span.y<4.95;
	float count = office_bays(parcel.x,parcel.y);
	float pitch = parcel.z/count;
	vec2 bay = vec2(span.x/pitch,span.y/3.15);
	vec2 cell = floor(bay);
	vec2 q = fract(bay);
	vec2 px = max(fwidth(span),vec2(.002));
	vec2 metres = vec2(pitch,3.15);
	if(lobby) {
		q.y = span.y/4.95;
		cell.y = 0.;
		metres.y = 4.95;
	}
	vec2 borders = min(q,1.-q)*metres;
	vec2 width = tower_margin(parcel.x,parcel.y,cell,pitch,seed);
	if (lobby) width = vec2(.083,.31);
	vec2 edge = borders-width;
	float recess = min(edge.x,edge.y);
	vec2 inside = smoothstep(-.54*px,.54*px,edge);
	float pane = inside.x*inside.y;
	float density = lot_hash(cell+seed*19.);
	float metal = 0.;
	vec3 normal = vec3(.5,.5,1.);
	vec3 orm = vec3(1.,.81,0.);
	vec3 tint = COLOR.rgb;
	vec3 lit = vec3(0.);
	vec2 st = vec2(span.x,-span.y)/(masonry ? 1.5 : 2.1023);
	vec3 base = masonry ? texture(brick_diff,st).rgb : texture(stone_diff,st).rgb;
	if (lod>.0) {
		normal = masonry ? texture(brick_nor_gl,st).rgb : texture(stone_nor_gl,st).rgb;
		normal.y = 1.-normal.y;
		orm = masonry ? texture(brick_arm,st).rgb : texture(stone_arm,st).rgb;
	}
	float rough = clamp(orm.g,.7,.9);
	vec3 colour = base*(masonry ? vec3(.82,.69,.59) : vec3(.74,.756,.73));
	if (abs(face.y)>.5) {
		vec2 flashing = abs(fract(span/vec2(1.1,3.2))-.5);
		colour *= .42+.12*step(.483,max(flashing.x,flashing.y));
		float cover = moisture*step(.5,face.y)*clamp(.67+.84*(1.-orm.r),0.,1.);
		colour *= 1.-.32*cover;
		rough = mix(.82,.28+.14*orm.g,cover);
	} else {
		vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
		vec3 right = cross(vec3(0.,1.,0.),face);
		float facing = clamp(dot(eye,face),.013,1.);
		vec2 slope = vec2(dot(eye,right),eye.y)/max(.28,facing);
		vec2 uv = (q*metres-width)/(metres-2.*width);
		vec2 inset = uv-slope*(masonry ? .246 : (area==2 ? .199 : .106))/(metres-2.*width);
		float depth = min(min(inset.x,1.-inset.x),min(inset.y,1.-inset.y));
		pane *= mix(1.,smoothstep(-.022,.014,depth),lod);
		float sash = 1.-smoothstep(.018,.036+px.x*.43,abs(uv.x-.5)*pitch);
		float transom = 1.-smoothstep(.022,.045+px.y*.39,abs(uv.y-.762)*metres.y);
		pane *= 1.-lod*max(transom, (masonry || lobby) ? sash : 0.);
		float edge_band = 1.-smoothstep(.019,.083+px.x*.21,abs(recess));
		if(!masonry && area!=2) {
			colour = mix(vec3(.15,.171,.18),vec3(.40,.27,.145),float(area==0)*(.36+.61*seed))*(.55+base*.96);
			metal = .79;
			rough = .335;
		}
		float head = (1.-smoothstep(.0,.16,abs(edge.y)))*step(.5,q.y);
		float wash = (1.-smoothstep(.0,.13,abs(edge.x)))*step(.5,q.y)*smoothstep(.32,.84,orm.g);
		colour *= 1.-lod*(.38*edge_band+.176*head+.153*wash);
		orm.r *= 1.-.26*head*lod;
		vec2 blinds = vec2(inset.x,inset.y-.095*slope.y);
		float folded = .5+.5*cos(41.*blinds.x+27.*density);
		float curtain = smoothstep(.31,.423,abs(blinds.x-.5)+.17*density);
		float shutter = smoothstep(.59,.64,blinds.y+.39*(density-.53))*step(.58,density);
		vec3 content = vec3(.39);
		if(lod>.001 && pane>0.) {
			float layer = floor(8.*fract(density*27.+.381966*cell.y))+(lobby || area==0 ? 0. : 8.);
			float mip = clamp(log2(max(px.x,px.y)*172.),0.,5.);
			vec3 suite = suite_volume(suites,vec2(inset.x,1.-inset.y),slope*vec2(-.87,.78),layer,mip);
			content = mix(content,.068+1.28*suite,lod);
			content = mix(content,vec3(.43,.366,.32)*(.66+.34*folded),.76*curtain*lod);
			content = mix(content,vec3(.34+.092*cos(blinds.y*119.)),shutter*lod);
		}
		vec3 ray = reflect(-eye,face);
		ray.y += .018*(density-.5);
		vec3 sky = mix(horizon,zenith,smoothstep(-.08,.71,ray.y));
		if(lod>.001 && pane>0.) sky = mix(sky,neighbour(ray,world,1.-lod),smoothstep(.0,.54,lod));
		float fresnel = pow(1.-facing,4.);
		// Allow the cobalt sky to read through daylight's low-emission glass.
        // A matte interior/copper facade still differs from a glazed tower.
        float sky_visibility=.16+.14*smoothstep(-.2,.5,ray.y);
        vec3 day_glass = mix(vec3(.034,.062,.079),sky*.48,sky_visibility);
        vec3 glass = mix(day_glass,mix(vec3(.015,.031,.042),tint*.11,.32),night);
        // Spandrel palette follows the lot and form. Keep the masonry scan
        // and the actual aperture mask; not a new arbitrary facade texture.
        float panel_style = parcel.y;
        if (!masonry && !lobby) {
            vec3 trim_mix = panel_style==0. ? vec3(.88,.93,.96) :
                panel_style==1. ? vec3(1.01,.95,.82) : panel_style==2. ? vec3(.67,.85,.87) : vec3(.94,.87,.79);
            colour*=trim_mix;
            float header=floor(cell.y+floor(seed*5.));
            float belt=1.-step(.4,mod(header,7.));
            colour*=mix(1.,.77+.20*seed,belt);
            rough=mix(rough,.48,belt*.45);
        }
		float coat = .108+.36*fresnel;
		vec3 reflection = sky*coat;
		vec3 lamps = tenancy(cell,seed,night);
		if(lobby) lamps = mix(lamps,vec3(.64,.377,.177),smoothstep(.24,.73,density));
		// Recessed reveal and the projecting lintel shade the room, not the sky.
		float reveal = smoothstep(.0,.14,depth)*(1.-.63*smoothstep(.72,.98,inset.y));
		content *= mix(1.,.19+.81*reveal,lod);
		if(area==3) glass *= vec3(.61,1.,1.43);
		glass += content*(.093-.074*night)*(1.-fresnel);
		// Windward walls catch spray, eaves shield the recessed glass.
		float windward = clamp(dot(-world_wind,face.xz)*.12,.0,1.);
		float runoff = moisture*lod*(.17+.53*windward+.26*(1.-orm.r));
		colour *= 1.-.32*runoff;
		rough = mix(rough,rough*.62,runoff);
		// One shade height per tenant run, broken at a real mullion.
		// Screen the desk below the head and retain the moving skyline.
		float suite_id=lot_hash(vec2(floor(cell.x*.33),cell.y)+seed*37.);
		float lowered=step(.49,suite_id)*(1.-float(masonry));
		float sill=smoothstep(.06,.21,inset.y);
		float screen=lowered*smoothstep(.38+.42*density,.43+.42*density,inset.y)*lod;
		float stripe=1.-smoothstep(.015,.067,min(borders.x,borders.y));
		vec3 cloth=mix(vec3(.13,.105,.074),vec3(.12,.162,.18),step(.76,suite_id));
		glass+=cloth*screen*(1.-fresnel)*(.36-.28*night);
		lamps*=mix(.71,1.,sill)*(1.-.39*screen);
		colour*=1.-lod*stripe*(.16+.13*(1.-orm.r));
		// Some tenants span a full double storey. A satin spandrel and
		// paired vertical reveals break the curtain wall in long views.
		float tier=mod(cell.y+floor(6.*seed),area==3 ? 7. : 5.);
		float fin=1.-smoothstep(.046,.149+px.x,abs(edge.x));
		float ledge=(1.-smoothstep(.26,.47+px.y,borders.y))*float(tier<1.);
		float satin=max(.68*fin,ledge)*float(!masonry && !lobby)*(1.-smoothstep(.52,1.32,px.y));
		if (lobby) {
			// Recessed shop plinth, lit return below the awning, grouped
			// displays instead of identical closed blinds in every bay.
			float group=lot_hash(vec2(floor(cell.x*.5),seed));
			vec3 linen=mix(vec3(.52,.34,.18),vec3(.23,.37,.39),step(.59,group));
			float fascia=smoothstep(.81,.85,uv.y);
			float plinth=1.-smoothstep(.043,.073,uv.y);
			float spill=smoothstep(.55,.83,inset.y)*(1.-fascia);
			glass=mix(glass,linen*.27,(fascia+plinth)*.87);
			content=mix(content,suite_volume(suites,vec2(inset.x,1.-inset.y),slope*vec2(-.87,.78),floor(8.*group),1.5),.62*lod);
			lamps=lamps*(1.-.88*max(fascia,plinth))+linen*(.092+spill*.71)*lod;
		}
		glass=mix(glass,mix(vec3(.082,.14,.161),vec3(.29,.22,.136),seed),satin);
		lamps*=1.-.86*satin;
		colour = mix(colour,glass,pane);
		lit = (lamps*content*(.26+1.31*night)*(1.-.74*fresnel)+reflection)*pane;
		rough = mix(rough,mix(.12+.082*density,.078+.04*density,moisture)+.26*satin,pane);
		metal = mix(metal,.052,pane);
		normal = mix(normal,vec3(.5,.5,1.),pane);
		orm.r = mix(orm.r,.57+.43*smoothstep(.0,.085,depth),pane);
		colour *= .51+.49*smoothstep(.0,1.18,span.y);
		if(echo_radius>=0.){
			float radius = reverse_echo ? 224.-echo_radius : echo_radius;
			float band = 1.-smoothstep(1.,14.,abs(distance(world,vec3(8100.,49.,-100.))-radius));
			lit += band*pane*(reverse_echo ? vec3(.16,.92,1.) : vec3(1.45,.67,.16));
		}
	}
	ALBEDO = colour;
	EMISSION = lit;
	METALLIC = metal;
	ROUGHNESS = rough;
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = .62*lod;
	AO = orm.r;
}
