shader_type spatial;
render_mode unshaded, cull_disabled;
// Silvered plane, one room in metres. Reflect the fitted envelope, not an
// arbitrary sky cube. This deliberately cannot show people or loose props.
uniform float vapour = 0.;
uniform float sky_fill = 1.;
uniform float circuit = 0.;
uniform float slide = 0.;
uniform float shower = 0.;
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
	vec2 footprint=max(fwidth(u)*2.5,vec2(.002));
	vec2 lines_uv=1.-smoothstep(vec2(.002),.016+blur+footprint,seams);
	lines_uv*=.022/(.022+footprint);
	float lines=1.-max(lines_uv.x,lines_uv.y);
	vec3 wall=(vec3(.20,.18,.155)+.23*texture(tile,u*.68,vapour*3.).rgb)*(.79+.21*lines);
	if (hit==t.z && bay_window) {
		vec2 w=p.xy-vec2(6.04,1.90);
		float frame=border(w,vec2(.9,.902),blur);
		float bars=smoothstep(.023,.036+blur,min(abs(w.x),abs(w.y-.485)));
		wall=mix(wall,mix(vec3(.061,.05,.047),vec3(.46,.63,.78)*(.67+.38*w.y)*sky_fill,bars),frame);
	}
	if (hit==t.x && p.x<5.) {
		float opening=border(p.zy-vec2(1.578,1.13),vec2(.648,1.13),blur);
		float leaf=p.z-1.578+1.10*slide;
		float door=border(vec2(leaf,p.y-1.13),vec2(.665,1.13),blur);
		float flute=.74+.18*cos(68.3*leaf);
		float pull=border(vec2(leaf-.567,p.y-1.17),vec2(.04,.138),blur);
		vec3 lacquer=mix(vec3(.079,.17,.155)*flute,vec3(.54,.35,.15),pull);
		wall=mix(wall,mix(vec3(.19,.129,.091)*(.57+.43*sky_fill),lacquer,door),opening);
	}
	vec3 rail=o+r*((-.025-o.z)/r.z);
	float stem=border(rail.xy-vec2(7.362,1.549),vec2(.019,.625),blur);
	float head=border(rail.xy-vec2(6.921,2.152),vec2(.17,.031),blur);
	float arm=border(rail.xy-vec2(7.145,2.17),vec2(.22,.022),blur);
	wall=mix(wall,vec3(.061,.082,.079)+.36*exp(-abs(rail.x-7.35)*120.),max(stem,max(head,arm)));
	vec2 fade=vec2(.74,.475)-abs(m);
	float lamp=exp(-fade.x*15.);
	float bevel=1.-smoothstep(.001,.009,min(fade.x,fade.y));
	wall=mix(wall,vec3(.50,.57,.51),.39*bevel);
	// The real shower rail, lit strip and hot spray feed this room-space
	// approximation. No second camera, scene texture or reflection atlas.
	if(shower>.0 && rail.y<2.13 && rail.y>.01 && abs(rail.x-6.921)<.33){
		float jet=1.-smoothstep(.035,.245+.04*(2.13-rail.y),abs(rail.x-6.921));
		wall=mix(wall,vec3(.42,.51,.53),jet*(.14+.046*sin(TIME*15.+rail.y*19.)));
	}
	float fog=vapour*(.31+.19*texture(tile,m*.93).r+.31*smoothstep(0.,.46,-m.y));
	fog*=1.-.46*lamp;
	vec3 silver=wall*(vec3(.54,.61,.65)+circuit*vec3(.66,.52,.36));
	ALBEDO=mix(silver,vec3(.48,.50,.46),fog)+vec3(1.,.84,.65)*lamp*(.034+.22*circuit);
}
