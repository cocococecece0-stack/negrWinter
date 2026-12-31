shader_type spatial;
render_mode unshaded, fog_disabled;
varying vec3 pigment;
varying vec3 at;
varying vec3 half_size;
varying vec3 face;
uniform float metres;
uniform float profile = 1.;

void vertex() {
	vec3 dim = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	half_size = .5*dim;
	at = VERTEX*dim;
	if (profile<1. && dim.y>.3 && max(dim.x,dim.z)<40.) {
		VERTEX.y -= (1.-profile)*max(0.,MODEL_MATRIX[3].y+at.y)/dim.y;
	}
	face = normalize(NORMAL / max(dim,vec3(.01)));
	float sun = max(0., dot(face, normalize(vec3(-.56,.72,-.57))));
	vec3 fill = vec3(.31,.40,.49) + max(0.,face.y)*.14;
	pigment = pow(COLOR.rgb,vec3(2.2)) * (fill + sun * vec3(.83,.73,.61));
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
