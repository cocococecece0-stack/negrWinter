shader_type spatial;
// Keep every setback and the window pitch on distant streamed blocks.
render_mode unshaded;
uniform bool night = false;
uniform vec3 horizon : source_color = vec3(.89,.65,.45);
uniform vec3 zenith : source_color = vec3(.09,.25,.42);
varying vec2 bay;
varying flat float orientation;
varying flat float wall;
void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 across = cross(vec3(0.,1.,0.),NORMAL);
	float w = length(mat3(MODEL_MATRIX)*across);
	bay = vec2((dot(VERTEX,across)+.5)*(w<14.5 ? max(2.,round(w/1.7)) : 12.),(p.y+.09)/3.15);
	orientation = dot(NORMAL,vec3(-.13,.23,.1));
	wall = 1.-abs(NORMAL.y);
}
void fragment(){
	vec2 px = max(fwidth(bay),vec2(.002));
	vec2 edge = abs(fract(bay)-.5);
	vec2 aperture = 1.-smoothstep(vec2(.43,.39)-px,vec2(.43,.39)+px,edge);
	float window = aperture.x*aperture.y*wall;
	float detail = 1.-smoothstep(.42,1.32,max(px.x,px.y));
	float seed = fract(dot(floor(bay),vec2(.381,.713))+orientation*4.);
	vec3 sky = mix(horizon,zenith,clamp(.56+orientation-VIEW.y*.46,0.,1.));
	vec3 base = COLOR.rgb*(night ? .083 : .47+orientation);
	ALBEDO = mix(base,sky*.44,window*.62)+vec3(.83,.45,.19)*window*detail*
		(night ? .8*step(.56,seed) : .28*step(.81,seed));
}
