shader_type spatial;
render_mode unshaded;

// Local +Y is the forward face of the existing cylinder on all four arms.
// Colour and walk permission come from the same phase packet as the actors.
uniform vec4 signals = vec4(0.,2.,1.,0.);
uniform sampler2D crossing_glyphs : repeat_disable, filter_linear_mipmap;
varying flat vec3 hue;
varying flat vec3 state; // powered, pedestrian, walk
varying vec2 lens_xy;
varying float front;
void vertex(){
	bool vertical = INSTANCE_CUSTOM.r < .5;
	float phase = vertical ? signals.x : signals.y;
	float walk = vertical ? signals.z : signals.w;
	float lens = round(INSTANCE_CUSTOM.g*3.);
	bool ped = lens>2.5;
	hue = lens<.5 ? vec3(.045,.95,.42) : (lens<1.5 ? vec3(1.,.44,.028) : vec3(1.,.037,.014));
	if(ped) hue = walk>.5 ? vec3(.55,1.,.82) : vec3(1.,.18,.038);
	state = vec3(float(ped || abs(phase-lens)<.5),float(ped),walk);
	lens_xy = VERTEX.xz/.136;
	front = max(0.,NORMAL.y);
}
void fragment(){
	float radius = length(lens_xy);
	float spread = max(.012,fwidth(radius));
	float aperture = (1.-smoothstep(.85-spread,.96+spread,radius))*front;
	float pixel = max(length(dFdx(lens_xy)),length(dFdy(lens_xy)));
	float plate = 1.;
	if(state.y>.5){
		vec2 uv = clamp(lens_xy*.5+.5,vec2(.01),vec2(.99));
		uv.x = (uv.x+1.-state.z)*.5;
		plate = texture(crossing_glyphs,uv).r;
		// Keep a stable colour cue when the entire signal is a few pixels.
		plate = mix(plate,.52,smoothstep(.16,.65,pixel));
	}
	// Fluted glass on vehicle lenses; once unresolved, integrate the
	// ridges to their mean instead of letting them shimmer in motion.
	float face = 1.-.18*radius*radius;
	float ridges = .105*cos(radius*50.)*(1.-smoothstep(.025,.12,spread))*(1.-state.y);
	float signal = aperture*plate*state.x*max(.26,face+ridges);
	vec3 smoked = vec3(.019,.024,.026)+aperture*(.025*hue+vec3(.007));
	vec2 grid=fract(lens_xy*10.)-.5;
	float dots=1.-smoothstep(.29,.46,length(grid));
	float emit=mix(.57+1.18*dots,1.,smoothstep(.019,.079,pixel));
	vec3 n=normalize(vec3(.59*lens_xy.x,1.,.59*lens_xy.y));
	vec3 eye=normalize((inverse(VIEW_MATRIX*MODEL_MATRIX)*vec4(VIEW,0.)).xyz);
	float glint=pow(max(0.,dot(n,normalize(eye+vec3(-.4,.65,-.49)))),32.);
	ALBEDO = smoked+1.63*hue*signal*emit+aperture*glint*vec3(.18,.221,.26);
}
