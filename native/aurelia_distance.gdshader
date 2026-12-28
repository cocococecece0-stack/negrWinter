shader_type spatial;
render_mode unshaded;
#include "res://native/aurelia_art/bays.gdshaderinc"
uniform bool night = false;
varying vec2 bays;
varying flat vec3 face;
varying flat float seed;
void vertex(){
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face = NORMAL;
	vec3 dim = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	float w = abs(face.x)>.5 ? dim.z : dim.x;
	vec2 center = MODEL_MATRIX[3].xz-vec2(8000.,0.);
	seed = lot_hash(floor(center)+face.xz);
	vec2 zone = round(center*.01);
	float count = zone.y<2. ? (zone.x<2. ? 11. : 8.) : (zone.x<2. ? 9. : 13.);
	bays = vec2((dot(VERTEX,cross(vec3(0.,1.,0.),face))+.5)*count,(p.y+.09)/3.15);
}
void fragment(){
	float sun = max(0.,dot(face,normalize(vec3(.81,.36,.45))));
	float fil = max(fwidth(bays.x),fwidth(bays.y));
	vec2 edge = abs(fract(bays)-.5);
	float rim = smoothstep(.367,.48,max(edge.x,edge.y));
	rim = mix(rim,.28,smoothstep(.17,.66,fil));
	vec3 tint = COLOR.rgb*(.33+.29*seed)*mix(vec3(.41,.49,.58),vec3(1.26,.89,.57),sun);
	vec3 wall = tint*(.67+rim*.89)*(night ? .087 : 1.);
	if(abs(face.y)>.5) wall = COLOR.rgb*(night ? .038 : .28);
	else {
		vec3 lamp = tenancy(floor(bays),seed,float(night));
		wall += mix(lamp,vec3(.19,.114,.079),smoothstep(.52,1.6,fil))*(night ? .81 : .048)*(1.-rim);
	}
	ALBEDO = wall;
}
