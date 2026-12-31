shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
uniform sampler2D survey : source_color, filter_linear_mipmap, repeat_disable;
uniform bool base_only = false;
uniform vec4 bounds;
uniform vec4 inset;
uniform float metres;
varying vec2 plan;
varying float height;
varying float lane;
varying float canal;

void vertex() {
	plan = VERTEX.xz;
	height = VERTEX.y;
	UV = (plan - bounds.xy) / bounds.zw;
	// Authored road / canal faces in relief.res (linear vertex colours).
	lane = 1.0-step(.012,distance(COLOR.rgb,vec3(.0802,.1095,.1170)));
	canal = 1.0-step(.011,distance(COLOR.rgb,vec3(.0097,.0782,.1248)));
}

void fragment() {
	if (plan.x>inset.x && plan.y>inset.y && plan.x<inset.z && plan.y<inset.w) {
		discard;
	}
	vec3 base = base_only ? COLOR.rgb : texture(survey, UV).rgb;
	// Resolve surveyed roads once they are several screen pixels wide.
	float near_ink = 1.-smoothstep(1.6,6.,metres);
	base = mix(base,vec3(.023,.046,.072),near_ink*lane);
	base = mix(base,vec3(.013,.071,.113),near_ink*canal);
	vec2 margin = min(UV,1.-UV);
	// Let the surveyed upland ridges and shore, rather than a rectangular
	// edge, define the last visible contour of the far miniature.
	float dist = min(margin.x,margin.y);
	float upland = smoothstep(52.,235.,height);
	float edge = smoothstep(.009,.049+upland*.035,dist);
	float slope = length(vec2(dFdx(height),dFdy(height))) / max(.01,metres);
	float rim = smoothstep(.29,1.4,slope)*(1.-smoothstep(.0,.062,dist));
	edge *= 1.-.81*rim;
	// Reconstruct the local gradient of relief.res in metres. Stable world
	// lighting through map rotation, with contours below one-pixel density.
	vec3 here = vec3(plan.x,height,plan.y);
	vec3 n = cross(dFdx(here),dFdy(here));
	n /= max(.000001,length(n));
	n *= sign(n.y);
	float light = dot(n,vec3(-.65,.57,-.5));
	float open_land = (1.-lane)*(1.-canal)*smoothstep(6.,54.,height);
	float broad = smoothstep(2.,13.,metres);
	float contour = abs(fract(height/60.+.5)-.5);
	float fw = max(.012,fwidth(height)*.017);
	float line = (1.-smoothstep(.0,fw,contour))*(1.-smoothstep(.12,.46,fw));
	base = mix(base,vec3(.42,.51,.58),open_land*smoothstep(155.,335.,height)*.58);
	base *= mix(1.,clamp(.38+light*1.2,.36,1.76)-.17*line,open_land*broad);
	base *= 1.0-.21*upland*rim;
	vec3 ground_clear = OUTPUT_IS_SRGB ? vec3(.07451,.09804,.12157) : vec3(.00651,.00972,.01370);
	ALBEDO = mix(ground_clear,base,mix(1.,edge,smoothstep(.9,7.,metres)));
}
