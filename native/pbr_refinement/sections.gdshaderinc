uniform sampler2D finish_base : source_color,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D finish_normal : hint_normal,repeat_disable,filter_linear_mipmap_anisotropic;
uniform sampler2D finish_orm : repeat_disable,filter_linear_mipmap_anisotropic;
uniform int district;
uniform bool industrial = false;

int finish_kind(int slot_id){
	if(district==0 && slot_id==6) return 1; // snow
	if(district==1 && (slot_id==2 || slot_id==4 || slot_id==7)) return 5;
	if(district==2){
		if(industrial) return slot_id==7 ? 8 : 0;
		if(slot_id==7) return 2;
		if(slot_id==5) return 3;
		if(slot_id==1) return 4;
	}
	if(district==3){
		if(slot_id==7) return 6;
		if(slot_id==2) return 7;
	}
	return 0;
}

void read_finish(int kind,vec2 uv,vec2 dx,vec2 dy,out vec3 base,out vec3 bump,out vec3 arm,out float fade){
	// Source mesh UV spans are 3 m on brick and 2 m on metals.
	float ratio = (kind==2 || kind==6) ? 2./3. : (kind==1 ? 2.10/2. :
			(kind==4 ? 3./1.90 : (kind==5 ? 2./2.50 : 1.)));
	uv *= ratio;
	dx *= ratio;
	dy *= ratio;
	if(kind==1 || kind==5){
		base = textureGrad(finish_base,fract(uv),dx,dy).rgb;
		bump = textureGrad(finish_normal,fract(uv),dx,dy).rgb;
		arm = textureGrad(finish_orm,fract(uv),dx,dy).rgb;
		// Remove the scan-wide tilt of snow_01, including lower mips.
		if(kind==1) bump.xy = clamp(bump.xy-vec2(.083,.092),vec2(.01),vec2(.99));
		fade = 0.;
	} else {
		int cell = kind==8 ? 3 : (kind==7 ? 1 : (kind==6 ? 0 : kind-2));
		PlateUV a = plate_grad(uv,cell,dx,dy);
		if(district==3){
			// Guild trim has 8 px margins, versus 16 px on the river sheet.
			a.st = a.centre+.484375*(fract(uv)-.5);
			float cap = min(1.,.0059/max(.00001,max(length(a.dx),length(a.dy))));
			a.dx *= cap;
			a.dy *= cap;
		}
		base = plate_colour(finish_base,a);
		bump = plate_detail(finish_normal,a);
		arm = plate_detail(finish_orm,a);
		if(kind==2 || kind==6){
			vec2 bias = kind==2 ? vec2(.054,.013) : vec2(.063,.053);
			bump.xy = clamp(bump.xy+bias,vec2(.01),vec2(.99));
		}
		fade = a.mean;
	}
}
