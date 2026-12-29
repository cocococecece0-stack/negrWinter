shader_type spatial;
// Exterior-only finish IDs from architecture_mesh. The existing order kit
// owns these padded plates. No separate reflection atlas or weather uniforms.
#include "res://native/morozov_facades/atlas.gdshaderinc"
#include "res://native/pbr_refinement/sections.gdshaderinc"
uniform sampler2D colour_plate : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_plate : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_plate : filter_linear_mipmap_anisotropic, repeat_disable;
varying flat int finish;
varying vec2 metres;
varying float recess;

void vertex() {
	finish = int(round(UV.x));
	vec3 axis = abs(NORMAL.y)>.93 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(axis,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	mat3 frame = mat3(MODEL_MATRIX);
	// Metric projection after the footprint and upper-floor span are fitted.
	vec3 delta = frame*VERTEX;
	metres = vec2(dot(delta,normalize(frame*TANGENT)),dot(delta,normalize(frame*BINORMAL)));
	metres.x += .25*mod(floor(MODEL_MATRIX[3].x+MODEL_MATRIX[3].z),13.);
	recess = .78+.22*smoothstep(-.28,.26,NORMAL.y);
}

void fragment(){
	vec3 tint = COLOR.rgb*COLOR.rgb;
	vec2 dx = dFdx(metres);
	vec2 dy = dFdy(metres);
	float close = 1.-smoothstep(42.,110.,length(VERTEX));
	bool oxide = finish==6;
	bool paint = finish==5;
	bool metal = finish==1 || paint || oxide;
	bool tile = finish==9;
	bool timber = finish==7;
	bool snow = finish==4;
	bool brick = finish==12;
	float rough = metal ? (paint ? .26 : .38) : (tile ? .34 : .81);
	float shine = metal && !paint ? .64 : 0.;
	float occlusion = recess;
	vec3 bump = vec3(.5,.5,1.);
	float amount = 0.;
	if(finish==2){
		// Only the projecting panes. The original room shader fills the
		// openings between blades, from the street to the district shell.
		float grazing = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
		tint *= .42+.31*grazing;
		rough = .115;
		SPECULAR = .54;
	} else if(close>0.){
		int cell = brick ? 1 : (metal ? 2 : (finish==13 ? 3 : 0));
		int kind = finish_kind(snow ? 6 : (tile ? 7 : (timber ? 5 : cell)));
		vec2 repeat_m = vec2(brick ? 3. : (cell==0 ? 2.10 : 2.));
		vec2 st = metres/repeat_m;
		vec3 base, detail, arm;
		float fade;
		if(kind==0){
			PlateUV a = plate_grad(st,cell,dx/repeat_m,dy/repeat_m);
			base = plate_colour(colour_plate,a);
			detail = plate_detail(normal_plate,a);
			arm = plate_detail(orm_plate,a);
			fade = a.mean;
		} else {
			read_finish(kind,st,dx/repeat_m,dy/repeat_m,base,detail,arm,fade);
		}
		float lum = dot(base,vec3(.25,.65,.1));
		vec3 pigment = tint*clamp(.67+1.65*lum,.57,1.61);
		float response = clamp(arm.g,.70,.90);
		if(brick){
			pigment = mix(pigment,base,.44);
		} else if(metal){
			float rust = oxide ? smoothstep(.046,.23,base.r-base.b) : 0.;
			pigment = mix(pigment,base,rust*.72);
			shine = mix(shine,paint ? .025 : max(arm.b,.74)*(1.-rust),close);
			response = mix(clamp(arm.g*.56,paint ? .17 : .23,paint ? .30 : .49),.87,rust);
		} else if(snow){
			pigment = tint*(.73+.38*lum);
			response = clamp(arm.g,.82,.96);
		} else if(tile || timber){
			response = clamp(arm.g*.71,tile ? .24 : .40,tile ? .51 : .60);
		}
		tint = mix(tint,pigment,close);
		rough = mix(rough,response,close);
		occlusion *= mix(1.,arm.r,close);
		amount = close*(1.-fade)*(metal ? .48 : .79);
		bump = detail;
	}
	ALBEDO = min(vec3(.84),tint);
	AO = occlusion;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = amount;
	ROUGHNESS = rough;
	METALLIC = shine;
}
