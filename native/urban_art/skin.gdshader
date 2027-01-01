shader_type spatial;
// Exterior-only finish IDs from architecture_mesh. The existing order kit
// owns these padded plates. No separate reflection atlas or weather uniforms.
#include "res://native/morozov_facades/atlas.gdshaderinc"
#include "res://native/pbr_refinement/sections.gdshaderinc"
uniform sampler2D colour_plate : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_plate : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_plate : filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://native/living/suite.gdshaderinc"
uniform sampler2DArray return_rooms : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec2 address;
varying flat int finish;
varying vec2 metres;
varying float recess;

void vertex() {
	finish = int(round(UV.x));
	address = floor(MODEL_MATRIX[3].xz * 2.);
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
	float rough = metal ? (paint ? .49 : .38) : (tile ? .39 : (timber ? .61 : .81));
	// Stable per bearing, independent of batching / approach distance.
	float age=fract(dot(mod(address,vec2(89.,83.)),vec2(.417,.163)));
	SPECULAR=metal ? .46 : .31;
	float shine = metal && !paint ? (oxide ? .27 : .64) : 0.;
	float occlusion = recess;
	vec3 bump = vec3(.5,.5,1.);
	float amount = 0.;
	if(finish==2){
		// Only the projecting panes. The original room shader fills the
		// openings between blades, from the street to the district shell.
		float grazing = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
		vec2 bay = metres / vec2(district==1 ? 1.52 : 2.12,3.15);
		vec2 footprint = max(fwidth(bay),vec2(.0001));
		vec2 aperture = fract(bay);
		vec2 rim = min(aperture,1.-aperture);
		vec2 mask = smoothstep(vec2(.024,.084),vec2(.044,.11)+footprint*.48,rim);
		float pane = mask.x*mask.y;
		float seed = fract(dot(mod(address,vec2(97.,101.)),vec2(.311,.073))+
				dot(floor(bay),vec2(.371,.793)));
		float lit = step(district==0 ? .88 : .69,seed);
		vec3 light = mix(vec3(1.,.69,.42),vec3(.57,.76,.94),step(.53,fract(seed*23.)));
		vec3 room = vec3(.17,.15,.125);
		if(close>0. && pane>.01){
			vec2 slope = vec2(-dot(VIEW,TANGENT),dot(VIEW,BINORMAL))/max(.095,dot(NORMAL,VIEW));
			vec2 entry = (aperture-vec2(.04,.1))/vec2(.92,.80);
			float layer = floor(fract(seed*13.)*16.);
			float mip = clamp(log2(max(footprint.x,footprint.y)*256.),0.,7.);
			vec3 sample_rgb = suite_volume(return_rooms,vec2(entry.x,1.-entry.y),slope*vec2(.84,1.02),layer,mip);
			room = mix(room,sample_rgb,close);
		}
		float inside = (1.-grazing)*pane;
		tint = mix(tint*.29,tint*(.41+.36*grazing)+room*.21*inside,pane);
		EMISSION = room*inside*light*mix(.035,.76,lit);
		occlusion *= .75+.23*pane;
		rough = mix(.47,.103,pane);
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
			float chalk=smoothstep(.12,.85,age+.38*(1.-arm.r)-.19*lum);
			if(paint){
				// Powder-coated frames, salt bloom on old seams. No car clearcoat.
				pigment=mix(pigment,vec3(.29,.28,.24),chalk*(1.-arm.r)*.26);
				response=clamp(.26+arm.g*.26+chalk*.22,.36,.76);
			} else {
				response=mix(clamp(arm.g*.61,.26,.56),.87,rust);
			}
		} else if(snow){
			pigment = tint*(.73+.38*lum);
			response = clamp(arm.g,.82,.96);
		} else if(tile || timber){
			response=tile ? clamp(arm.g*.69+.08*age,.26,.59) :
				clamp(arm.g*(district==2?.74:.93)+.12*age,.38,.82);
		}
		tint = mix(tint,pigment,close);
		rough = mix(rough,response,close);
		occlusion *= mix(1.,arm.r,close);
		amount = close*(1.-fade)*(metal ? .65 : (snow ? .83 : 1.04));
		bump = detail;
	}
	ALBEDO = min(vec3(.84),tint);
	AO = occlusion;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = amount;
	ROUGHNESS = rough;
	METALLIC = shine;
}
