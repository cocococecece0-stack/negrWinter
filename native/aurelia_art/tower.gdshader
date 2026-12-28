shader_type spatial;
#include "bays.gdshaderinc"
uniform sampler2DArray suites : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D brick_diff : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D brick_nor_gl : hint_normal, filter_linear_mipmap;
uniform sampler2D brick_arm : filter_linear_mipmap;
uniform sampler2D stone_diff : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_nor_gl : hint_normal, filter_linear_mipmap;
uniform sampler2D stone_arm : filter_linear_mipmap;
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
	float style = mod(block.x*5.+block.y*3.+step(0.,center.x-100.*block.x)+2.*step(0.,center.y-100.*block.y),4.);
	parcel = vec4(step(2.,block.x)+2.*step(2.,block.y),style,axis,lot_hash(floor(center)+face.xz));
	span = vec2(dot(VERTEX*dim,TANGENT)+.5*axis,world.y+.09);
	if (abs(face.y)>.5) span = vec2(world.x,-world.z);
}
// Intersect the reflected direction with the opposite side of the same
// twenty-metre lots. The street grid is 100 m, with centres at +/-29 m.
vec3 neighbour(vec3 r, vec3 at, float seed, float mip) {
	vec2 block = mod(at.xz+50.,100.)-50.;
	vec2 dist = mix(vec2(19.),vec2(61.),step(vec2(0.),block*sign(r.xz)));
	vec2 t = (dist-block*sign(r.xz))/max(abs(r.xz),vec2(.001));
	float run = abs(face.x)>.5 ? t.x : t.y;
	vec3 hit = at+r*run;
	float across = abs(face.x)>.5 ? hit.z : hit.x;
	float lane = abs(mod(across+50.,100.)-50.);
	float height = 27.+72.*lot_hash(floor((hit.xz+50.)*.01)+seed);
	float cover = (1.-smoothstep(8.,11.,abs(lane-29.)))*(1.-smoothstep(height-1.,height+1.,hit.y));
	vec3 sky = mix(horizon,zenith,smoothstep(-.08,.71,r.y));
	vec2 q = vec2(across*.59,hit.y/3.15);
	vec2 edge = abs(fract(q)-.5);
	float trim = smoothstep(.39,.49,max(edge.x,edge.y));
	vec3 shell = sky*(.112+.14*trim)+tenancy(floor(q),seed,night)*(.064+.46*night)*(1.-trim);
	return mix(sky,shell,cover*(1.-.49*mip))*(.26+.74*smoothstep(-.47,.07,r.y));
}
void fragment(){
	int area = int(parcel.x);
	float seed = parcel.w;
	float distance_m = length(VERTEX);
	float lod = 1.-smoothstep(47.,114.,distance_m);
	bool masonry = area==1 || (area==0 && parcel.y==1.);
	bool lobby = span.y<4.95;
	float count = area==1 ? 8. : (area==2 ? 9. : (area==3 ? 13. : 11.));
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
	vec2 width = masonry ? vec2(.255,.415) : vec2(.052,.145);
	if (area==2) width = vec2(.159,.302);
	if (area==3 && mod(cell.y+parcel.y,3.)==1.) width.y=.066;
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
		orm = masonry ? texture(brick_arm,st).rgb : texture(stone_arm,st).rgb;
	}
	float rough = clamp(orm.g,.7,.9);
	vec3 colour = base*(masonry ? vec3(.82,.69,.59) : vec3(.74,.756,.73));
	if (abs(face.y)>.5) {
		vec2 flashing = abs(fract(span/vec2(1.1,3.2))-.5);
		colour *= .42+.12*step(.483,max(flashing.x,flashing.y));
		rough = mix(.82,.44,wet);
	} else {
		vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
		vec3 right = cross(vec3(0.,1.,0.),face);
		float facing = max(.013,dot(eye,face));
		vec2 slope = vec2(dot(eye,right),eye.y)/max(.28,facing);
		vec2 uv = (q*metres-width)/(metres-2.*width);
		vec2 inset = uv-slope*(masonry ? .175 : .082)/metres;
		float depth = min(min(inset.x,1.-inset.x),min(inset.y,1.-inset.y));
		pane *= mix(1.,smoothstep(-.022,.014,depth),lod);
		float sash = 1.-smoothstep(.018,.036+px.x*.43,abs(uv.x-.5)*pitch);
		float transom = 1.-smoothstep(.022,.045+px.y*.39,abs(uv.y-.762)*metres.y);
		pane *= 1.-lod*max(transom, (masonry || lobby) ? sash : 0.);
		float edge_band = 1.-smoothstep(.019,.083+px.x*.21,abs(recess));
		if(!masonry && area!=2) {
			colour = mix(vec3(.15,.171,.18),vec3(.49,.28,.108),float(area==0)*(.36+.61*seed))*(.55+base*.96);
			metal = .79;
			rough = .335;
		}
		colour *= 1.-.48*edge_band*lod;
		vec2 blinds = vec2(inset.x,inset.y-.095*slope.y);
		float folded = .5+.5*cos(41.*blinds.x+27.*density);
		float curtain = smoothstep(.31,.423,abs(blinds.x-.5)+.17*density);
		float shutter = smoothstep(.59,.64,blinds.y+.39*(density-.53))*step(.58,density);
		vec3 content = vec3(.39);
		if(lod>.001) {
			vec2 origin = clamp(inset,vec2(0.),vec2(1.))*.73+.135;
			vec2 ray = -slope*vec2(.29,.255);
			vec2 limit = (.48-sign(ray)*(origin-.5))/max(abs(ray),vec2(.001));
			float run = clamp(min(limit.x,limit.y),0.,1.);
			vec2 hit = clamp(origin+ray*run,vec2(.01),vec2(.99));
			float layer = floor(8.*fract(density*27.))+(lobby || area==0 ? 0. : 8.);
			float mip = clamp(log2(max(px.x,px.y)*172.),0.,5.);
			vec3 suite = textureLod(suites,vec3(hit.x,1.-hit.y,layer),mip).rgb;
			suite = mix(vec3(.083,.071,.056),suite,smoothstep(.53,1.,run));
			content = mix(content,.068+1.28*suite,lod);
			content = mix(content,vec3(.43,.366,.32)*(.66+.34*folded),.76*curtain*lod);
			content = mix(content,vec3(.34+.092*cos(blinds.y*119.)),shutter*lod);
		}
		vec3 ray = reflect(-eye,face);
		ray.y += .018*(density-.5);
		vec3 sky = neighbour(ray,world,seed,1.-lod);
		float fresnel = pow(1.-facing,4.);
		vec3 glass = mix(vec3(.017,.046,.06),tint*.13,.38);
		float coat = .108+.36*fresnel;
		vec3 reflection = sky*coat;
		vec3 lamps = tenancy(cell,seed,night);
		if(lobby) lamps = max(lamps,vec3(.62,.36,.181));
		if(area==3) glass *= vec3(.61,1.,1.43);
		glass += content*(.093-.074*night)*(1.-fresnel);
		colour = mix(colour,glass,pane);
		lit = (lamps*content*(.29+1.59*night)*(1.-.74*fresnel)+reflection)*pane;
		rough = mix(rough,.063+.045*density+.044*wet,pane);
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
