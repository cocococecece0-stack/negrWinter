shader_type spatial;
render_mode unshaded, fog_disabled;
#include "district_lod.gdshaderinc"
uniform bool north_sheet=false;
varying vec3 pigment;
varying float cluster;
varying vec3 at;
varying vec3 half_size;
varying vec3 face;
uniform float metres;
uniform bool alpine = false;
uniform float profile = 1.;
uniform bool world_relief=false;
uniform float world_vertical=1.;
uniform vec4 city0;
uniform vec4 city1;
uniform vec4 city2;
uniform vec4 city3;

bool contains(vec2 p,vec4 b) {
	return all(greaterThanEqual(p,b.xy)) && all(lessThanEqual(p,b.zw));
}

void vertex() {
	vec3 dim = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	half_size = .5*dim;
	at = VERTEX*dim;
	if (profile<1. && dim.y>.3 && max(dim.x,dim.z)<40.) {
		VERTEX.y -= (1.-profile)*max(0.,MODEL_MATRIX[3].y+at.y)/dim.y;
	}
	cluster=1.;
	if (world_relief || north_sheet) {
		// All primitive pieces of a parcel follow a shared datum and value.
		// Only landmark heights are exaggerated; widths and XZ remain real.
		vec2 plan = MODEL_MATRIX[3].xz;
		float emphasis=1.;
		float datum=0.;
		if (contains(plan,city0)) {
			// Do not draw one equally bright skyscraper for every 100 m cell.
			// All parcel pieces use their cell centre, preventing roofs from
			// peeling off a wall when the display elevation is reduced.
			float district=quarter(round(plan*.01)*100.);
			cluster=mix(1.,district,smoothstep(3.5,11.,metres));
			emphasis=mix(.12,1.2,district);
		}
		else if (contains(plan,city1)) { emphasis=2.05; datum=-32.; }
		else if (contains(plan,city2)) { emphasis=3.25; datum=-32.; }
		else if (contains(plan,city3)) { emphasis=4.1; datum=68.; }
		float height=max(0.,MODEL_MATRIX[3].y+at.y-datum*world_vertical);
		VERTEX.y += height*(emphasis-1.)*smoothstep(4.,12.,metres)/max(.01,dim.y);
	}
	face = normalize(NORMAL / max(dim,vec3(.01)));
	float sun = max(0., dot(face, normalize(vec3(-.56,.72,-.57))));
	vec3 fill = vec3(.25,.32,.40) + max(0.,face.y)*.18;
	// Immutable parcel topology, sunlit warm roofs and colder facades.
	float block_hash = fract(sin(dot(floor(MODEL_MATRIX[3].xz),vec2(12.9898,78.233)))*43758.55);
	vec3 ink = pow(COLOR.rgb,vec3(2.2))*(.93+.14*block_hash);
	ink = mix(ink,pow(vec3(.85,.82,.75),vec3(2.2)), max(0.,face.y)*(.19+.16*float(world_relief)));
	pigment = ink * (fill + sun * vec3(.97,.86,.73));
	// Small parcels remain in their actual footprint but recede into the
	// ground tone instead of sparkling against every neighbour at fit.
	pigment=mix(pow(vec3(.47,.54,.54),vec3(2.2)),pigment,.17+.83*cluster);
	if (alpine) {
		vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		vec3 n=normalize(mat3(MODEL_MATRIX)*(NORMAL/max(dim*dim,vec3(.0001))));
		float light=max(0.,dot(n,normalize(vec3(-.6,.62,-.41))));
		float cap=smoothstep(.64,.97,n.y)*(1.-smoothstep(-780.,690.,p.z));
		pigment=mix(vec3(.094,.135,.153),vec3(.63,.73,.78),cap)*(.47+.73*light);
		half_size=vec3(0.);
	}
}
void fragment() {
	vec3 rgb = pigment;
	float detail = 1. - smoothstep(.8,4.,metres);
	vec3 inset = half_size-abs(at);
	if (half_size.y>2.) {
		if (face.y>.98) {
			float rim = min(inset.x,inset.z);
			rgb *= 1. + detail*(.31*(1.-smoothstep(.25,.56,rim))-.19*(1.-smoothstep(.65,1.3,rim)));
		} else if (abs(face.y)<.1) {
			float span = abs(face.x)>.7 ? at.z : at.x;
			float band = abs(fract((at.y+half_size.y)/3.15)-.54);
			float pier = abs(fract(span/2.55)-.5);
			float glass = (1.-smoothstep(.15,.28,band))*(1.-smoothstep(.2,.39,pier));
			rgb *= .63+.42*smoothstep(-half_size.y,half_size.y,at.y);
			rgb = mix(rgb, rgb*vec3(.24,.42,.54), glass*detail*smoothstep(.6,1.,inset.y));
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? pow(max(rgb,vec3(0.)),vec3(1./2.2)) : rgb;
}
