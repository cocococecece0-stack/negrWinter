shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "district_lod.gdshaderinc"
uniform sampler2D survey : source_color, filter_linear_mipmap, repeat_disable;
uniform bool base_only = false;
uniform vec4 bounds;
uniform vec4 inset;
uniform float metres;
uniform vec4 city0;
uniform vec4 city1;
uniform vec4 city2;
uniform vec4 city3;
varying vec2 plan;
varying float height;
varying float lane;
varying float canal;
varying float side_street;

void vertex() {
	plan = VERTEX.xz;
	height = VERTEX.y;
	UV = (plan - bounds.xy) / bounds.zw;
	// Authored road / canal faces in relief.res (linear vertex colours).
	lane = 1.0-step(.013,distance(COLOR.rgb,vec3(.0865,.1119,.1195)));
	side_street = 1.0-step(.014,distance(COLOR.rgb,vec3(.1779,.2159,.2423)));
	canal = 1.0-step(.011,distance(COLOR.rgb,vec3(.0097,.0782,.1248)));
}

float grain(vec2 at) {
	vec2 k=floor(at);
	vec2 f=fract(at);
	f=f*f*(3.-2.*f);
	vec4 q=fract(sin(vec4(dot(k,vec2(12.9898,78.233)),dot(k+vec2(1.,0.),vec2(12.9898,78.233)),dot(k+vec2(0.,1.),vec2(12.9898,78.233)),dot(k+vec2(1.),vec2(12.9898,78.233))))*43758.5453);
	return mix(mix(q.x,q.y,f.x),mix(q.z,q.w,f.x),f.y);
}

float extent_weight(vec2 p,vec4 bnd,float span) {
	vec2 r=min(p-bnd.xy,bnd.zw-p);
	return smoothstep(-18.,span,min(r.x,r.y));
}

void fragment() {
	if (plan.x>inset.x && plan.y>inset.y && plan.x<inset.z && plan.y<inset.w) {
		discard;
	}
	vec3 raw = OUTPUT_IS_SRGB ? pow(max(COLOR.rgb,vec3(0.)),vec3(1./2.2)) : COLOR.rgb;
	vec3 base = base_only ? raw : texture(survey, UV).rgb;
	float built0=extent_weight(plan,city0,340.);
	float built1=extent_weight(plan,city1,95.);
	float built2=extent_weight(plan,city2,35.);
	float built3=extent_weight(plan,city3,28.);
	float builtup=max(max(built0,built1),max(built2,built3));
	// The relief plate is one texel per ~8 m; avoid magnifying green ink
	// under the Gothic courts. Local mottling is render-only stone finish.
	float fine=grain(plan/8.)*.55+grain(plan/2.3)*.30+grain(plan/.8)*.15;
	vec3 slate=OUTPUT_IS_SRGB?vec3(.435,.447,.451):vec3(.158,.168,.172);
	base=mix(base,slate*(.84+.29*fine),built3*(1.-smoothstep(2.,5.,metres))*.90);
	// The original survey is dense street ink for near navigation. At overview
	// use the already-authored natural land palette around the real parcels.
	// This suppresses the broad flat stamp of the northern cadastral cells
	// without removing a single street at street scale.
	base=mix(base,raw,built0*.79*smoothstep(4.,13.,metres));
	float near_ink = 1.-smoothstep(1.6,6.,metres);
	base = mix(base,vec3(.023,.046,.072),near_ink*lane);
	base = mix(base,vec3(.013,.071,.113),near_ink*canal);
	// Omit subpixel secondary streets on the overview only. The actual
	// street geometry, centreline and all interaction remain on zoom.
	float distant=smoothstep(3.5,12.,metres);
	if (side_street>.99 && metres>6.) discard;
	float importance=quarter(plan);
	float broad=grain(plan/368.)*.65+grain(plan/102.)*.35;
	// Low-frequency blue snow / stone replaces the rectangular high-
	// frequency cadastral stamp in the north; snow patches cross its margin.
	vec3 snowfield = OUTPUT_IS_SRGB ? vec3(.50,.585,.59) : vec3(.215,.300,.307);
	snowfield*=.85+.22*broad;
	base=mix(base,snowfield,built0*distant*(.50+.29*(1.-importance))*(1.-canal));
	base=mix(base,base*.78,built0*distant*lane*(.28+.42*importance));
	vec3 here = vec3(plan.x,height*mix(1.,2.3,distant),plan.y);
	vec3 n = cross(dFdx(here),dFdy(here));
	n /= max(.000001,length(n));
	n *= sign(n.y);
	float land = max(smoothstep(-32.68,-26.,height),builtup)*(1.-canal);
	float water = 1.-land;
	// A fixed world key light, darker steep faces, and warm low ground.
	// This changes the display only; routes and altitude still use real metres.
	float face = dot(n,normalize(vec3(-.61,.66,-.44)));
	float rock = smoothstep(.18,.68,1.-n.y);
	float summit = smoothstep(118.,303.,height);
	float shoulder = smoothstep(27.,143.,height);
	float variation = grain(plan/135.)*.64+grain(plan/43.)*.36;
	float high = max(summit,shoulder*rock*.55);
	float dry = smoothstep(6200.,7780.,plan.y);
	vec3 hue = mix(vec3(.93,.96,1.04),vec3(1.15,1.08,.91),dry);
	base *= mix(vec3(.79,1.04,1.09),hue,land);
	vec3 limestone = OUTPUT_IS_SRGB ? vec3(.65,.64,.60) : vec3(.38,.365,.32);
	vec3 snow = OUTPUT_IS_SRGB ? vec3(.83,.88,.9) : vec3(.61,.686,.724);
	base = mix(base,limestone,land*rock*shoulder*.67);
	base = mix(base,snow,land*high*(.55+.25*variation));
	float beam = clamp(.63+.67*face-.23*rock+.20*(variation-.5),.35,1.27);
	base *= mix(1.,beam,land*(1.-lane)*smoothstep(.9,8.,metres));
	base *= 1.+water*(variation-.55)*.14;
	// Fit the map through its authored corners; let the baked fringe fade
	// across its natural silhouette instead of outlining a rectangle.
	vec2 margin = min(UV,1.-UV);
	float dist = min(margin.x,margin.y);
	float ragged = .022*grain(plan/450.)+.009*grain(plan/132.);
	float edge = smoothstep(-.013-ragged,.032+ragged*.70,dist);
	vec3 horizon = OUTPUT_IS_SRGB ? vec3(.1098,.1608,.20) : vec3(.01161,.02201,.03310);
	ALBEDO = mix(horizon,base,mix(1.,edge,smoothstep(.9,7.,metres)));
}
