shader_type spatial;
render_mode unshaded;
#include "res://native/urban_art/apertures.gdshaderinc"
#include "res://native/aurelia_art/bays.gdshaderinc"
#include "res://native/environment/conditions.gdshaderinc"
uniform vec3 sun_direction;
uniform vec3 sun_color : source_color;
uniform vec3 sky_color : source_color;
uniform bool night = false;
varying vec2 bays;
varying flat float pitch;
varying vec3 local_m;
varying flat vec3 face;
varying flat vec4 parcel;
void vertex(){
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face = NORMAL;
	vec2 center = MODEL_MATRIX[3].xz-vec2(8000.,0.);
	vec2 block = round(center*.01);
	float zone = step(2.,block.x)+2.*step(2.,block.y);
	float style = office_style(block,step(vec2(0.),center-100.*block));
	float count = office_bays(zone,style);
	float seed = lot_hash(floor(center)+face.xz);
	pitch = max(.76,(abs(face.x)>.5 ? length(MODEL_MATRIX[2].xyz) : length(MODEL_MATRIX[0].xyz))/count);
	parcel = vec4(zone,style,seed,length(MODEL_MATRIX[1].xyz));
	bays = vec2((dot(VERTEX,cross(vec3(0.,1.,0.),face))+.5)*count,(p.y+.09)/3.15);
	local_m = vec3(p.xz-MODEL_MATRIX[3].xz,p.y+.09);
}
void fragment(){
	float sun = max(0.,dot(face,sun_direction));
	float zone = parcel.x;
	float key = parcel.y;
	float seed = parcel.z;
	vec2 footprint = max(fwidth(bays),vec2(.001));
	float fil = max(footprint.x,footprint.y);
	vec2 edge = abs(fract(bays)-.5);
	vec2 opening = .5-tower_margin(zone,key,floor(bays),pitch,seed)/vec2(pitch,3.15);
	if(local_m.z<4.95) opening = vec2(.452,.413);
	vec2 cut = 1.-smoothstep(opening-footprint*.54,opening+footprint*.54,edge);
	float area = mix(cut.x*cut.y,4.*opening.x*opening.y,smoothstep(.36,1.25,fil));
	float lobby = 1.-smoothstep(5.2,6.8,local_m.z);
	float office = float(zone==0. || zone==3.);
	float spandrel = 1.-smoothstep(.05,.13+footprint.y*.4,abs(fract(bays.y+.025)-.1));
	float pier = smoothstep(.43,.494,abs(fract((bays.x+key)*.333333)-.5));
	float floor_band = 1.-smoothstep(.04,.13,abs(fract((bays.y+key)*.2)-.07));
	float detail = 1.-smoothstep(.55,1.4,fil);
	area *= 1.-detail*(.37*pier+.19*floor_band);
	vec3 tint = COLOR.rgb*(.32+.16*seed)*(vec3(.25,.31,.38)+.41*sky_color+sun_color*sun*.94);
	vec3 trim = zone==1. ? vec3(1.21,.85,.65) : zone==3. ? vec3(.76,.96,1.15) : vec3(1.);
	vec3 trim_mix=key==0. ? vec3(.88,.93,.96) :
        key==1. ? vec3(1.01,.95,.82) : key==2. ? vec3(.67,.85,.87) : vec3(.94,.87,.79);
    vec3 stone = tint*trim*mix(vec3(1.),trim_mix,1.-float(zone==1.))*(.86+.23*pier*office-.28*spandrel*detail-.27*lobby);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	vec3 env = mix(vec3(.024,.045,.06),sky_color,smoothstep(-.33,.64,ray.y));
	float sky_visibility=.16+.14*smoothstep(-.2,.5,ray.y);
    vec3 glass = mix(tint*.36,env*(.24+.23*sun),.46+office*.25);
    glass += env*.48*sky_visibility*(1.-float(night))*.56;
	float grouping = lot_hash(vec2(seed,floor(bays.y*.5)));
	glass *= .84+.23*grouping;
	vec3 lamp = tenancy(floor(bays),seed,float(night));
	lamp = mix(lamp,vec3(.157,.111,.069),smoothstep(.52,1.6,fil));
	vec3 wall = mix(stone,glass,area)*(night ? .077 : 1.);
	wall += lamp*(night ? .72 : .028)*area;
	if(abs(face.y)>.5){
		wall = COLOR.rgb*(night ? .038 : .28);
		if(parcel.w<.5){
			float road = 1.-smoothstep(6.,8.,min(abs(local_m.x),abs(local_m.y)));
			wall = mix(vec3(.185,.165,.143),vec3(.054,.052,.05),road);
			wall *= (night ? .14 : .95)*(1.-.27*world_film.y);
		}
	}
	ALBEDO = wall;
}
