shader_type spatial;
// UV.x is a per-face finish ID. No alpha sorting, screen copy or extra lights.
uniform sampler2D plaster : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D plaster_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D metal : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D timber_arm : filter_linear_mipmap, repeat_enable;
// Same PBR response as architecture_trim for the seven finishes present
// here. No suite contact masks, floor grout, snow or corrosion branches.
varying flat float finish;
varying flat vec3 base;
varying vec2 uv_m;
void vertex(){
	finish = UV.x;
	base = COLOR.rgb*COLOR.rgb;
	vec3 axis = abs(NORMAL.y)>.92 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(axis,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	vec3 p = VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	uv_m = vec2(dot(p,TANGENT),dot(p,BINORMAL));
}
void fragment(){
	vec3 albedo = base;
	vec3 glow = vec3(0.);
	float detail = 1.-smoothstep(16.,48.,length(VERTEX));
	float rough = .77;
	float metallic = 0.;
	vec2 arm = vec2(1.,rough);
	vec3 n = vec3(.5,.5,1.);
	if(finish==2.){
		rough = .15;
		metallic = .2;
		float f = 1.-max(dot(NORMAL,VIEW),0.);
		glow = base*(.27+.68*f*f*f);
	} else if(finish==3.){
		glow = base*1.8;
		rough = .27;
	} else if(finish==1.){
		rough = .39;
		metallic = .48;
		if(detail>0.){
			vec2 st = uv_m*.4;
			albedo *= mix(1.,.72+1.6*texture(metal,st).g,detail);
			n = texture(metal_n,st).rgb;
			arm = texture(metal_arm,st).rg;
		}
	} else if(finish==7.){
		vec2 st = uv_m*.5;
		vec3 wood = texture(timber,st).rgb;
		// Retain lacquer and hull colours in the far index buffer.
		albedo = mix(base,wood*mix(vec3(.77),base*3.,.41),detail*.86);
		rough = .54;
		if(detail>0.) {
			n = texture(timber_n,st).rgb;
			arm = texture(timber_arm,st).rg;
		}
	} else if(finish==10.){
		vec2 thread = uv_m*270.;
		float visible = 1.-smoothstep(.14,.55,length(fwidth(thread)));
		albedo *= .91+.17*texture(plaster,uv_m*2.).r+visible*.08*sin(thread.x*6.28)*cos(thread.y*6.28);
		rough = .96;
		arm.y = rough;
	} else if(detail>0.){
		albedo *= mix(1.,.46+1.27*texture(plaster,uv_m).r,detail);
		n = texture(plaster_n,uv_m).rgb;
		arm = texture(plaster_arm,uv_m).rg;
		if(finish==5.) rough = .54;
	}
	ALBEDO = albedo;
	EMISSION = glow;
	METALLIC = metallic;
	AO = mix(1.,arm.r,detail);
	ROUGHNESS = mix(rough,clamp(arm.g,.2,.94),detail*.6);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = detail*.43;
}
