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
// One optional instance parameter. Named cast and previews use the neutral default.
instance uniform vec4 variation = vec4(0.);
instance uniform vec4 expression = vec4(0.);
uniform vec3 dye : source_color;
uniform vec3 piping : source_color;
uniform float grey;
uniform vec3 hair_tint : source_color=vec3(1.);
uniform float cheek_flush=0.;
uniform vec3 iris_tone : source_color = vec3(1.);
uniform bool workshirt=false;
uniform bool guild;
uniform bool distant;
uniform bool close_page=false;

// Same UV for every hm08 island. Invert the continuous two-axis packing
// from cast7/source/skin.py. The face window keeps its 2048 texels/UV.
vec2 portrait_uv(vec2 st){
	vec2 px=2048.*st;
	vec2 start=vec2(1504.,800.);
	vec2 edge=vec2(240.,128.);
	vec2 end=start+512.;
	return (min(px,start)*edge/start+clamp(px-start,vec2(0.),vec2(512.))
		+max(px-end,vec2(0.))*(256.-edge)/(2048.-end))/768.;
}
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
	if(lane==1 && COLOR.a<.5 && !distant){
		VERTEX+=NORMAL*(COLOR.g*variation.x+COLOR.b*variation.y);
	}
	// Imported TEXCOORD_1 is already in glTF orientation. Unused islands
	// have zero X. Lids and lower face use disjoint ranges on the skin.
	if(!distant && (lane==1 || lane==4 || lane==9) && UV2.x>.001){
		bool mouth=UV2.x>.5;
		vec2 delta=UV2-vec2(mouth?.75:.25,.5);
		VERTEX.yz+=delta*(mouth?expression.y/5.04:expression.x/12.);
	}
	pattern=vec2((mod(UV.x,2.)-.05)/.9,UV.y);
}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	// Textiles, skin and uncoated leather are dielectrics; reserve hard
	// highlights for the actual hardware and cornea.
	SPECULAR=.27;
	vec3 rgb;
	vec3 arm=vec3(1.,.73,0.);
	vec3 n=vec3(.5,.5,1.);
	float normal_strength=1.;
	vec2 st=clamp(pattern,vec2(.001),vec2(.999));
	if(lane==0){
		rgb=distant?atlas(cells.x,st).rgb:texture(cloth,st).rgb;
		float light=dot(rgb,vec3(.23,.68,.09));
		if(workshirt){
			// Dye the white cotton insert and leave worn blue bibs visible.
			float cotton=smoothstep(.35,.8,light)*(1.-smoothstep(.06,.27,abs(rgb.b-rgb.r)));
			rgb=mix(rgb,rgb*vec3(.18,.27,.28),cotton);
		}
		// Leave high-value trim, the shirt front and opaque buttons readable.
		float ink=(1.-smoothstep(.26,.71,light))*(guild?.69:.38);
		rgb=mix(rgb,light*(.3+2.6*dye),ink);
		rgb*=1.+variation.z*vec3(.27,.06,-.23)*ink;
		// Washed blue denim has studio highlights baked into its albedo.
		// Keep the worn seams, but the light of a real scene must supply
		// the bright highlight. Hue weighting leaves white shirts alone.
		float peak=max(rgb.r,max(rgb.g,rgb.b));
		float blue=smoothstep(.09,.36,(rgb.b-rgb.r)/max(peak,.01))*smoothstep(.015,.17,(rgb.g-rgb.r)/max(peak,.01));
		float worn=OUTPUT_IS_SRGB?smoothstep(.38,.74,peak):smoothstep(.12,.51,peak);
		rgb*=1.-.44*blue*worn;
		if(!distant){
			arm=texture(cloth_orm,st).rgb;
			n=texture(cloth_gl,st).rgb;
			arm.g=clamp(.67+.83*(arm.g-.67)+variation.z*.045,.64,.93);
			// Fine grain lives on the real cloth pattern, not in screen space.
			if(length(VERTEX)<4.5){
				vec2 yarn=texture(fibre_gl,st*16.).rg-.5;
				float fade=1.-smoothstep(1.25,4.5,length(VERTEX));
				n.xy=clamp(n.xy+yarn*.36*fade,vec2(.02),vec2(.98));
			}
		}
	}else if(lane==1){
		vec2 page=close_page?portrait_uv(st):st;
		rgb=distant?atlas(cells.y,st).rgb:texture(portrait,page).rgb;
		// The source portraits contain already-lit highlights. Keep their
		// complexion and channel ratios, but roll off the baked brightest
		// values so faces do not turn into a white mask beneath a lamp.
		float peak=max(rgb.r,max(rgb.g,rgb.b));
		float over=OUTPUT_IS_SRGB?smoothstep(.53,.91,peak):smoothstep(.245,.81,peak);
		rgb*=1.-.33*over;
		// The skin atlas has the same UV islands for these original heads.
		// A very soft warm cheek tint is kept in the skin response, not a
		// glossy full-face overlay or additional subsurface render pass.
		vec2 cheek0=(st-vec2(.868,.468))*vec2(28.,35.);
		vec2 cheek1=(st-vec2(.868,.549))*vec2(28.,35.);
		float warm=max(exp(-dot(cheek0,cheek0)),exp(-dot(cheek1,cheek1)))*cheek_flush;
		rgb=mix(rgb,rgb*vec3(1.14,.85,.83),warm);
		arm.g=.62;
		SPECULAR=.22;
		if(!distant){
			arm=texture(portrait_orm,page).rgb;
			if(!close_page){
				arm.g=clamp(.62+(arm.g-.533)*2.35,.48,.79);
			}
			// A warm diffuse edge from incident light. No emissive fill,
			// transmission buffer or dependence on a PC renderer.
			float rim=1.-clamp(dot(NORMAL,VIEW),0.,1.);
			rgb*=1.+vec3(.13,.018,-.021)*rim*rim;
			normal_strength=close_page?1.18:1.12;
			n=texture(portrait_gl,page).rgb;
		}
	}else if(lane>=2 && lane<=4){
		vec4 sample_kit=distant?atlas(15.,st):texture(details,st);
		rgb=sample_kit.rgb;
		if(!distant){
			n=texture(details_gl,st).rgb;
			arm=texture(details_orm,st).rgb;
		}
		if(lane==2){
			if(sample_kit.a<.39) discard;
			// Hair atlas rows 0-1 are cuts, row 3 contains eyebrows.
			// Studio shine is baked into the dark cuts. Roll it off
			// without flattening blond and copper hair or silver dye.
			vec2 cell=floor(st*4.);
			if(cell.y<2.) {
				// Include the painted roots of a light cut, whose baked
				// crown highlight otherwise shows as a separate shell.
				rgb*=hair_tint;
				// Preserve the strand values of ash and very dark hair under
				// both cold daylight and the amber hall lamps.
				if(close_page && cell.x==1. && cell.y==0.) rgb*=vec3(.76,.89,.99);
				float value=dot(rgb,vec3(.31,.56,.13));
				// Keep strand separation at the dark end of the dye range.
				rgb+=vec3(.004,.0024,.0018)+vec3(.045,.031,.025)*sqrt(value);
			} else if(cell.y==3.) {
				// A softer brow, still alpha-tested like the scalp.
				rgb=max(rgb,vec3(.034,.019,.014));
			}
			if(cell.y<2.){
				float peak=max(rgb.r,max(rgb.g,rgb.b));
				float gloss=OUTPUT_IS_SRGB?smoothstep(.16,.56,peak):smoothstep(.025,.30,peak);
				rgb*=1.-.48*gloss;
			}
			float silver=clamp(grey+variation.w,0.,.67);
			rgb=mix(rgb,vec3(dot(rgb,vec3(.23,.68,.09))+.13),silver);
			// Rough highlights follow the actual strands, not a polished
			// helmet-shaped lobe over every cut or UV card.
			arm.g=clamp(arm.g-.085,.54,.81);
			if(!distant && cell.y<2.){
				// Fibre grazing reflection with the actual card tangent.
				float graze=1.-abs(dot(VIEW,NORMAL));
				rgb+=vec3(.041,.035,.031)*graze*graze*sample_kit.a;
			}
			SPECULAR=.19;
			normal_strength=.85;
		}else if(lane==3){
			arm.g=clamp(arm.g-.22,.40,.72);
		}else{
			if(!distant){
				vec2 eye=clamp((st*4.-vec2(2.,3.)-.0175)/.965+
					vec2(expression.z,expression.w),vec2(.002),vec2(.998));
				rgb=texture(irises,(eye+iris_cell)*.5).rgb;
				// The two eyes occupy diagonally opposed UV islands. Keep
				// their limbus, pupil and wet surface on the same moving UV.
				vec2 centre=eye.x>eye.y?vec2(.705,.295):vec2(.295,.705);
				float radius=length(eye-centre);
				float iris=1.-smoothstep(.090,.106,radius);
				float pupil=1.-smoothstep(.030,.045,radius);
				float rim=smoothstep(.073,.094,radius)*(1.-smoothstep(.094,.115,radius));
				rgb*=mix(vec3(.74,.68,.63),mix(vec3(1.),iris_tone,.68),iris);
				rgb*=1.-.34*rim;
				rgb=mix(rgb,vec3(.009,.006,.005),pupil*.81);
				// A corneal bulge under moving light, no white disc or emission.
				float lens=1.-smoothstep(.05,.145,radius);
				rgb*=1.-.24*smoothstep(.06,.174,radius);
				rgb*=1.+.13*iris*(1.-pupil);
				// Moisture changes the lobe, not the albedo of a painted glint.
				n=vec3(vec2(.5)+(eye-centre)*vec2(.34,-.34)*lens,1.);
				arm=vec3(.91,mix(.28,.128,iris),0.);
				SPECULAR=mix(.27,.43,iris);
			}else{arm.g=.40;SPECULAR=.30;}
		}
	}else if(lane==9){
		// Tapered lash roots / wet inner rim share the resident draw.
		bool margin=st.y>.5;
		rgb=margin?vec3(.23,.094,.063):vec3(.021,.012,.009);
		arm.g=margin?.21:.69;
	}else{
		vec2 seam=st*vec2(2.8,1.25);
		float grain=distant?.17:texture(weave,seam).g;
		if(!distant){
			arm=texture(fibre_orm,seam).rgb;
			n=texture(fibre_gl,seam).rgb;
		}
		rgb=(lane==5?piping:dye)*(.68+grain*2.2);
		arm.g=clamp(.35+.63*arm.g,.68,.93);
		if(lane==8){rgb=vec3(.022,.028,.035)*(.65+grain*2.1); arm.g=.66;}
		if(lane==6){
			// Burnished edges along both sides of the actual cut.
			float edge=1.-smoothstep(.007,.035,min(st.x,1.-st.x));
			rgb=vec3(.085,.036,.017)*(.83+1.3*grain+.37*edge);
			arm.g=.65-.16*edge;
			normal_strength=.58;
		}
	}
	// The first vertex channel stores local hemisphere accessibility.
	// Godot supplies white on legacy and far surfaces without vertex colour.
	float visibility=clamp(COLOR.r,0.,1.);
	float occlusion=1.-visibility;
	ALBEDO=rgb*(1.-occlusion*vec3(.27,.36,.37));
	AO=arm.r*(1.-.81*occlusion);
	ROUGHNESS=arm.g;
	// No metal in these UV lanes. Fasteners/brass are separate surfaces.
	METALLIC=0.;
	NORMAL_MAP=n;
	NORMAL_MAP_DEPTH=normal_strength*(1.-smoothstep(7.,22.,length(VERTEX)));
}
