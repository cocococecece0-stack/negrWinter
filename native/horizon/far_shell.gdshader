shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;
// Same surveyed volumes and exact cell ownership as hinterland. Dimensions in metres.
uniform vec2 chart_shift;
uniform float inner;
uniform float night;
uniform vec3 sky_edge : source_color = vec3(.46,.55,.63);
uniform bool select_faces = false;
varying vec3 base;
varying vec2 elev;
varying flat vec4 parcel;
varying flat float zone;

float lot(vec2 v) {
	vec3 p=fract(vec3(v.xyx)*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
void vertex(){
	vec2 anchor=MODEL_MATRIX[3].xz;
	bool owned=inner>0. && length(round(anchor*.01)*100.-CAMERA_POSITION_WORLD.xz)<=inner;
	if(select_faces){
		vec3 axis=mat3(MODEL_MATRIX)*NORMAL;
		float side=dot(axis,CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz);
		owned=owned || abs(side)<=.5*dot(axis,axis);
		if(side<0.){
			// A half turn preserves the winding of the selected face.
			VERTEX*=NORMAL.y>.5 ? vec3(-1.,-1.,1.) : vec3(-1.,1.,-1.);
			NORMAL=-NORMAL;
		}
	}
	POSITION=owned ? vec4(-2.,-2.,-2.,1.) : PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	base=pow(COLOR.rgb,vec3(2.2));
	vec2 q=anchor+chart_shift;
	zone=q.y<7000. ? (q.x>5750. ? -1. : 0.) : (q.x<0. ? 1. : 2.);
	vec3 size=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	bool end=abs(NORMAL.x)>.5;
	float width=end ? size.z : size.x;
	elev=(vec2(end ? VERTEX.z : VERTEX.x,VERTEX.y)+.5)*vec2(width,size.y);
	parcel=vec4(width,size.y,lot(floor(q)*.125),abs(NORMAL.y));
}
void fragment(){
	// The original finish remains on non-urban shapes and the fourth city's chart.
	vec3 tone=base;
	vec2 pixel=max(fwidth(elev),vec2(.03));
	vec3 glow=vec3(0.);
	if(zone>=0.){
		float north=1.-step(.5,zone);
		float office=1.-step(.5,abs(zone-1.));
		vec3 glass=mix(vec3(.069,.103,.126),vec3(.093,.17,.21),office);
		if(parcel.w>.5){
			tone=mix(base*.82,vec3(.43,.49,.54),north*.58);
		} else if(parcel.y>5.7 && parcel.x>4.){
			vec2 count=max(vec2(1.),round(parcel.xy/vec2(2.6+parcel.z,3.36+.28*office)));
			vec2 pitch=parcel.xy/count;
			vec2 uv=elev/pitch;
			vec2 span=pixel/pitch;
			vec2 win=vec2(.47,.46)+vec2(.24,.21)*office+vec2(.11,.06)*parcel.z;
			vec2 aperture=1.-smoothstep(win*.5-span*.47,win*.5+span*.47,abs(fract(uv)-.5));
			// Approach the mean pane coverage before a mullion becomes subpixel.
			vec2 filtered=mix(aperture,win,smoothstep(.35,.83,span));
			float corner=min(elev.x,parcel.x-elev.x);
			float band=smoothstep(0.,pixel.x+.63,corner);
			float cap=1.-smoothstep(.12,.62+pixel.y,parcel.y-elev.y);
			float shaft=smoothstep(.08,.16+pixel.x/parcel.x,abs(elev.x/parcel.x-(.22+.56*parcel.z)));
			float panes=filtered.x*filtered.y*band*(.59+.41*shaft)*(1.-cap*.86);
			tone=mix(base*(.72+.24*shaft+.08*parcel.z),glass,panes);
			tone=mix(tone,mix(vec3(.10,.13,.14),vec3(.46,.5,.54),north),cap*.64);
			float occ=step(.81,lot(floor(uv)+parcel.z*93.));
			occ=mix(occ,.05+.18*parcel.z,smoothstep(.3,.85,max(span.x,span.y)));
			// At long range the bands survive the floor pattern. Reflect a
			// fraction of the director's current horizon on the outward glazing.
			float grazing=1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.);
			float side_light=.051+.27*grazing*grazing;
			vec3 rim=sky_edge*side_light*(.52+.48*shaft)*(.58+.42*parcel.z);
			glow=panes*rim+mix(vec3(.54,.291,.108),vec3(.32,.42,.48),office*step(.4,parcel.z))*panes*occ*night;
		}
	}
	ALBEDO=tone;
	EMISSION=glow;
	ROUGHNESS=.85;
}
