shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// Single two-sided pane. Do not copy the screen or sample a refraction buffer.
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
varying vec2 metres;

void vertex() {
	metres = VERTEX.xy;
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	float angle = 1.0 - clamp(dot(n,VIEW),0.0,1.0);
	// IOR 1.52, Schlick approximation at the air/glass interface.
	float f = 0.04258 + 0.95742*pow(angle,5.0);
	vec3 r = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
	vec3 environment = mix(horizon,zenith,smoothstep(0.0,0.75,r.y));
	// Frosted kick panels and two narrow, interrupted safety bands.
	float lower = 1.0-smoothstep(-0.575,-0.555,metres.y);
	float line = 1.0-smoothstep(0.009,0.015,abs(abs(metres.y-0.166)-0.047));
	float mark = line*(1.0-smoothstep(0.24,0.29,abs(fract(metres.x*4.0)-0.5)));
	ALBEDO = mix(vec3(0.045,0.126,0.143),vec3(0.65,0.7,0.68),mark);
	EMISSION = environment*(0.42+0.58*f);
	ROUGHNESS = 0.104+0.34*lower+0.18*mark;
	SPECULAR = 0.53;
	ALPHA = clamp(0.085+0.83*f+0.32*lower+0.47*mark,0.0,0.96);
}
