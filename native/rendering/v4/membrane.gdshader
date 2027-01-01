shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D threads:hint_normal,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D fabric_arm:repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 key_ray;
uniform vec3 beam:source_color;
uniform vec4 shelter; // direct light, cloud density, crossing, precipitation

void vertex(){
	if(!OUTPUT_IS_SRGB){
		COLOR.rgb=mix(pow((COLOR.rgb+.055)/1.055,vec3(2.4)),COLOR.rgb/12.92,lessThanEqual(COLOR.rgb,vec3(.04045)));
	}
}
void fragment(){
	vec3 normal_tex=texture(threads,UV).rgb;
	vec3 arm=texture(fabric_arm,UV).rgb;
	float dry=1.-shelter.w;
	vec3 dye=COLOR.rgb;
	// Fabrics transmit along the key, unlike the dark edging and metal fasteners.
	float seam=smoothstep(.085,.37,dye.r)*(1.-smoothstep(.28,.63,dye.g));
	vec3 sun_view=mat3(VIEW_MATRIX)*key_ray;
	float incidence=max(0.,-dot(NORMAL,sun_view));
	float forward=max(0.,-dot(VIEW,sun_view));
	float light=shelter.x*(1.-shelter.y*.83);
	float loft=.31+.69*shelter.z;
	ALBEDO=dye*mix(.72,1.,dry)*(.86+.14*arm.r);
	ROUGHNESS=mix(.5,.75,dry)+arm.g*.18;
	SPECULAR=.22;
	NORMAL_MAP=normal_tex;
	NORMAL_MAP_DEPTH=.63;
	AO=arm.r;
	BACKLIGHT=vec3(.57,.235,.065)*seam*(.4+.6*dry)*arm.r;
	// A small forward-scattering lobe, no transparent overlay on the rig.
	EMISSION=beam*dye*arm.r*seam*(.11+.93*forward*forward)*incidence*light*loft;
}
