shader_type spatial;
render_mode cull_disabled;
// A single skinned draw. Integral UV bands identify the original pattern,
// exposed skin, hair cards, footwear, eyes, wrap, leather and millinery.
uniform sampler2D cloth : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D cloth_gl : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D cloth_orm : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D portrait : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D portrait_gl : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D portrait_orm : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D details : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D details_gl : hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D details_orm : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D weave : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fibre_gl : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D fibre_orm : filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D irises : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec2 iris_cell;
instance uniform vec4 expression = vec4(0.);
uniform vec3 dye : source_color;
uniform vec3 piping : source_color;
uniform float grey;
uniform bool guild;
uniform bool distant;
uniform sampler2D sheet : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec2 cells;
vec4 atlas(float index,vec2 uv){
	vec2 cell=vec2(mod(index,4.),floor(index*.25));
	return texture(sheet,(cell+(.015625+uv*.96875))*.25);
}
varying flat int lane;
varying vec2 pattern;
void vertex(){
	lane=int(floor(UV.x*.5));
	// Imported TEXCOORD_1 is already in glTF orientation. Unused islands
	// have zero X. Lids and lower face use disjoint ranges on the skin.
	if(!distant && (lane==1 || lane==4) && UV2.x>.001){
		bool mouth=UV2.x>.5;
		vec2 delta=UV2-vec2(mouth?.75:.25,.5);
		VERTEX.yz+=delta*(mouth?expression.y/5.04:expression.x/12.);
	}
	pattern=vec2((mod(UV.x,2.)-.05)/.9,UV.y);
}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	SPECULAR=.5;
	vec3 rgb;
	vec3 arm=vec3(1.,.73,0.);
	vec3 n=vec3(.5,.5,1.);
	float normal_strength=1.;
	vec2 st=clamp(pattern,vec2(.001),vec2(.999));
	if(lane==0){
		rgb=distant?atlas(cells.x,st).rgb:texture(cloth,st).rgb;
		float light=dot(rgb,vec3(.23,.68,.09));
		// Leave high-value trim, the shirt front and opaque buttons readable.
		float ink=(1.-smoothstep(.26,.71,light))*(guild?.69:.38);
		rgb=mix(rgb,light*(.3+2.6*dye),ink);
		if(!distant){
			arm=texture(cloth_orm,st).rgb;
			n=texture(cloth_gl,st).rgb;
			arm.g=clamp(arm.g,.56,.92);
		}
	}else if(lane==1){
		rgb=distant?atlas(cells.y,st).rgb:texture(portrait,st).rgb;
		arm.g=.53;
		if(!distant){
			arm=texture(portrait_orm,st).rgb;
			// Keep a soft skin response. Do not give cheek planes the
			// same specular lobe as the moist cornea.
			arm.g=clamp(.54+(arm.g-.533)*2.6,.415,.71);
			SPECULAR=.31;
			normal_strength=1.17;
			n=texture(portrait_gl,st).rgb;
		}
	}else if(lane>=2 && lane<=4){
		vec4 sample_kit=distant?atlas(15.,st):texture(details,st);
		rgb=sample_kit.rgb;
		if(!distant){
			n=texture(details_gl,st).rgb;
			arm=texture(details_orm,st).rgb;
		}
		if(lane==2){
			if(sample_kit.a<.37) discard;
			rgb=mix(rgb,vec3(dot(rgb,vec3(.23,.68,.09))+.13),grey);
			arm.g=clamp(arm.g-.11,.52,.78);
			normal_strength=.72;
		}else if(lane==3){
			arm.g=clamp(arm.g-.31,.31,.59);
		}else{
			if(!distant){
				vec2 eye=clamp((st*4.-vec2(2.,3.)-.0175)/.965+
					vec2(expression.z,expression.w),vec2(.002),vec2(.998));
				rgb=texture(irises,(eye+iris_cell)*.5).rgb;
				rgb*=vec3(.82,.77,.74);
				// Single opaque corneal highlight from the real scene lights.
				n=vec3(.5,.5,1.);
				arm=vec3(.94,.145,0.);
				SPECULAR=.36;
			}else arm.g=.29;
		}
	}else{
		vec2 seam=st*vec2(2.8,1.25);
		float grain=distant?.17:texture(weave,seam).g;
		if(!distant){
			arm=texture(fibre_orm,seam).rgb;
			n=texture(fibre_gl,seam).rgb;
		}
		rgb=(lane==5?piping:dye)*(.68+grain*2.2);
		arm.g=clamp(.35+.63*arm.g,.68,.93);
		if(lane==8){rgb=vec3(.022,.028,.035)*(.65+grain*2.1); arm.g=.53;}
		if(lane==6){
			// Burnished edges along both sides of the actual cut.
			float edge=1.-smoothstep(.007,.035,min(st.x,1.-st.x));
			rgb=vec3(.085,.036,.017)*(.83+1.3*grain+.37*edge);
			arm.g=.54-.18*edge;
			normal_strength=.58;
		}
	}
	ALBEDO=rgb;
	AO=arm.r;
	ROUGHNESS=arm.g;
	METALLIC=arm.b;
	NORMAL_MAP=n;
	NORMAL_MAP_DEPTH=normal_strength*(1.-smoothstep(7.,22.,length(VERTEX)));
}
