shader_type spatial;
render_mode unshaded, cull_disabled;
// Silvered plane, one room in metres. Reflect the fitted envelope, not an
// arbitrary sky cube. This deliberately cannot show people or loose props.
uniform float vapour = 0.;
uniform float circuit = 0.;
uniform float slide = 0.;
uniform bool bay_window = false;
uniform sampler2D tile : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 eye;
void vertex() {
	eye = transpose(mat3(MODELVIEW_MATRIX)) * (MODELVIEW_MATRIX * vec4(VERTEX,1.)).xyz;
}
float border(vec2 p, vec2 half_width, float pen) {
	vec2 e=abs(p)-half_width;
	return 1.-smoothstep(-pen,pen,max(e.x,e.y));
}
void fragment() {
	vec2 m=(UV-.5)*vec2(-1.48,-.95);
	vec3 o=vec3(6.18+m.x,1.764+m.y,3.222);
	vec3 r=normalize(vec3(-eye.x,eye.y,min(eye.z,-.0001)));
	vec3 t=(mix(vec3(4.505,.016,-.65),vec3(7.5,3.30,-.65),step(vec3(0.),r))-o)
		/ (mix(vec3(-1.),vec3(1.),step(vec3(0.),r))*max(abs(r),vec3(.0001)));
	float hit=min(min(t.x,t.y),t.z);
	vec3 p=o+r*hit;
	vec2 u=(t.z<=hit ? p.xy : (t.x<=hit ? p.zy : p.xz));
	float blur=.008+.058*vapour;
	vec2 seams=abs(fract(u*2.5+.5)-.5);
	float lines=smoothstep(.002,.016+blur,min(seams.x,seams.y));
	vec3 wall=(vec3(.20,.18,.155)+.23*texture(tile,u*.68,vapour*3.).rgb)*(.79+.21*lines);
	if (hit==t.z && bay_window) {
		vec2 w=p.xy-vec2(6.04,1.90);
		float frame=border(w,vec2(.9,.902),blur);
		float bars=smoothstep(.023,.036+blur,min(abs(w.x),abs(w.y-.485)));
		wall=mix(wall,mix(vec3(.061,.05,.047),vec3(.46,.63,.78)*(.67+.38*w.y),bars),frame);
	}
	if (hit==t.x && p.x<5.) {
		float door=border(p.zy-vec2(1.578-1.10*slide,1.13),vec2(.665,1.13),blur);
		wall=mix(wall,vec3(.047,.086,.084),door);
	}
	vec3 rail=o+r*((-.025-o.z)/r.z);
	float stem=border(rail.xy-vec2(7.362,1.549),vec2(.019,.625),blur);
	float head=border(rail.xy-vec2(6.921,2.152),vec2(.17,.031),blur);
	float arm=border(rail.xy-vec2(7.145,2.17),vec2(.22,.022),blur);
	wall=mix(wall,vec3(.061,.082,.079)+.36*exp(-abs(rail.x-7.35)*120.),max(stem,max(head,arm)));
	vec2 fade=vec2(.74,.475)-abs(m);
	float lamp=exp(-min(fade.x,fade.y)*15.);
	float fog=vapour*(.31+.19*texture(tile,m*.93).r+.31*smoothstep(0.,.46,-m.y));
	vec3 silver=wall*(vec3(.54,.61,.65)+circuit*vec3(.66,.52,.36));
	ALBEDO=mix(silver,vec3(.48,.50,.46),fog)+vec3(1.,.84,.65)*lamp*(.034+.22*circuit);
}
