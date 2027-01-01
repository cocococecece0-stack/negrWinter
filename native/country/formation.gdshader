shader_type spatial;
render_mode cull_disabled;
uniform sampler2D street : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D street_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D street_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pier : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pier_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pier_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D drift : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wetness;
uniform vec3 shift;
varying vec3 pos;
varying vec3 slope;

void vertex(){
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz+shift;
	slope=NORMAL;
	vec3 axis=abs(NORMAL.x)>.83?vec3(0.,0.,1.):vec3(1.,0.,0.);
	if(round(COLOR.r*10.)==1.) axis=vec3(COLOR.b*2.-1.,0.,COLOR.a*2.-1.);
	BINORMAL=normalize(cross(axis,NORMAL));
	TANGENT=normalize(cross(NORMAL,BINORMAL));
}
void fragment(){
	float code=round(COLOR.r*10.);
	vec2 t=UV/3.;
	vec2 g=pos.xz/3.;
	float metal=0.;
	float snow=COLOR.g;
	vec2 n;
	vec3 base,ar;
	float pool=0.;
	float salt_bridge=0.;
	vec3 snow_color=vec3(.48,.53,.56);
	// Broader density and crown wear use a rotated aerial scan rather
	// than copying the road strip down its length.
	float stain=.45;
	if(code<3.5 || code==6.){
		vec2 site=mat2(vec2(.6,-.8),vec2(.8,.6))*pos.xz;
		vec3 windrow=texture(drift,site/80.).rgb;
		stain=smoothstep(.26,.72,windrow.g);
		snow_color=windrow*vec3(.82,.89,.96);
	}
	if(code==1. || code==2.){
		base=texture(street,t).rgb;
		ar=texture(street_arm,t).rgb;
		n=texture(street_n,t).rg;
		if(code==1.){
			// Chart-independent metres along the Salt Bridge approach. The fade
			// crosses tile boundaries; other roads keep their existing finish.
			vec2 reach=abs(pos.xz-vec2(-1885.,6535.));
			salt_bridge=(1.-smoothstep(37.,82.,reach.x))*(1.-smoothstep(193.,257.,reach.y));
			float lane=abs(UV.x-6.);
			float width=.056+min(.23,fwidth(UV.x));
			float band=(1.-smoothstep(.04,width,abs(lane-5.38)))+(1.-smoothstep(.04,width,lane))*step(.45,fract(UV.y/7.));
			vec3 grit=texture(gravel,g).rgb;
			vec3 ballast=texture(gravel_arm,g).rgb;
			float coarse=ballast.r;
			float edge=smoothstep(4.96,6.04,lane+grit.g*.64+.39*stain-.29*coarse);
			float along=UV.y*.153;
			float bias=.12*sin(along)+.063*sin(along*.39);
			float tyre=1.-smoothstep(.08,.42,abs(abs(lane-2.68+bias)-.79));
			pool=clamp(tyre*(.07+.29*stain+.34*(1.-coarse))+.13*grit.g,0.,.7);
			// Mix off-axis asphalt to break rows of identical cracks.
			vec2 rotated=mat2(vec2(.8,-.6),vec2(.6,.8))*g;
			// Remilled bays. Stagger the cuts between lanes and abrade the
			// old paint at the edges. The same cuts drive reflectance and relief.
			float station=UV.y+step(6.,UV.x)*14.7;
			float cut=floor(station/31.7);
			float crew=fract(sin(mod(cut,127.)*7.83)*31.75);
			float tooth=(coarse-.86)*.13+(grit.r-.23)*.2;
			vec2 saw=abs(vec2(lane-1.39-crew*2.61,mod(station,31.7)-10.))+tooth;
			vec2 footprint=fwidth(UV);
			vec2 joint=saw-vec2(.52+.57*crew,1.25+3.8*crew);
			float dst=max(joint.x,joint.y);
			float aa=.013+max(footprint.x,footprint.y)*.58;
			float repair=(1.-smoothstep(-aa,aa,dst))*step(.41,crew);
			float bitumen=(1.-smoothstep(.012,aa+.046,abs(dst)))*step(.41,crew)*(1.-smoothstep(.06,.4,aa));
			float offset=clamp(.18+.41*stain+.36*repair,0.,1.);
			base=mix(base,texture(street,rotated).rgb,offset);
			vec2 across=normalize(COLOR.ba*2.-1.);
			// Inverse of the same atlas rotation followed by road projection.
			mat2 road=mat2(vec2(across.x,-across.y),vec2(across.y,across.x));
			vec2 cut_n=mat2(vec2(.8,.6),vec2(-.6,.8))*(texture(street_n,rotated).rg-.5);
			n=mix(n,.5+road*cut_n,offset);
			n=mix(n,.5+road*(texture(gravel_n,g).rg-.5),edge*.87);
			ar=mix(ar,ballast,edge);
			base=mix(base*(1.-.17*repair-.35*bitumen),grit,edge*.87)*(1.-pool*.24);
			pool=clamp(pool+.34*bitumen,0.,.85);
			float scuff=clamp(.45+.54*ar.g-.25*tyre-.38*(1.-coarse)-.63*repair,0.,1.);
			vec3 paint=vec3(.59,.54,.4);
			if(salt_bridge>0.){
				// Tar between stones stays blue-grey; the ochre is confined to
				// the unwashed gutter. Reuse the actual aggregate and drift scans.
				float stone=dot(base,vec3(.21,.72,.07));
				vec3 tar=mix(base,stone*vec3(.92,.99,1.05),.81);
				float grain=(grit.g-grit.r)*.26+(coarse-.83)*.09;
				float grit_line=smoothstep(4.65,5.89,lane+.49*(stain-.5));
				tar*=clamp(.93+.14*stain+.26*grain+.075*tyre*(stain-.46),.82,1.12);
				vec3 shoulder=mix(tar,grit*vec3(.93,.84,.68),.31+.24*stain);
				base=mix(base,mix(tar,shoulder,grit_line),salt_bridge);
				// Thin weathered edge paint and intermittent warm centre paint.
				// Integrate width over one pixel instead of widening distant lines.
				float px=max(footprint.x,.004);
				vec2 lines=vec2(lane-5.38,lane);
				vec2 coverage=clamp((lines+.5*px+vec2(.057,.066))/px,vec2(0.),vec2(1.))
				            -clamp((lines+.5*px-vec2(.057,.066))/px,vec2(0.),vec2(1.));
				// A dashed line loses its edges beyond the resolution limit.
				float along_px=clamp(footprint.y/7.,.001,.5);
				float duty=.55;
				float dash=mix(1.-smoothstep(duty*.5-along_px*.5,duty*.5+along_px*.5,
				             abs(fract(UV.y/7.-.225)-.5)),duty,smoothstep(.15,.5,along_px));
				float intact=clamp(.52+.45*stain+.26*coarse-.42*repair-.12*tyre,.22,.94);
				band=mix(band,coverage.x+coverage.y*dash,salt_bridge);
				scuff=mix(scuff,intact,salt_bridge);
				paint=mix(paint,mix(vec3(.56,.44,.23),vec3(.62,.64,.61),step(3.,lane)),salt_bridge);
			}
			base=mix(base,paint,clamp(band*scuff,0.,1.));
			// Recessed steel lips at the pier expansion bays, spaced by
			// actual panels (seven samples per span). Pixel footprint fades
			// the joint before it aliases into a line across the horizon.
			if(salt_bridge>0. && UV.y>294. && UV.y<820.){
				float crosscut=abs(mod(UV.y+17.5,35.)-17.5);
				float joint_mask=(1.-smoothstep(.08,.23,footprint.y))*salt_bridge;
				float inset=(1.-smoothstep(.021,.039,crosscut))*joint_mask;
				float lip=(1.-smoothstep(.064,.084,crosscut))*joint_mask;
				base=mix(base,vec3(.097,.102,.111)*ballast.r,lip);
				base*=1.-.78*inset;
				ar.g=mix(ar.g,.42,lip);
				pool=max(pool,inset);
				n.g+=.077*lip*(1.-inset);
			}
			ar.g=mix(ar.g,.59,.71*bitumen+.15*tyre);
			// A ploughed deck holds salt and slush on its edges, not broad
			// chalky patches floating across both traffic lanes.
			snow*=mix(1.,mix(.14,.94,smoothstep(4.55,5.91,lane+.41*stain)),salt_bridge);
			snow*=clamp(.01+edge*(.19+.69*stain)+.38*(1.-tyre)*smoothstep(.035,.28,grit.g)*stain,0.,1.);
		}else{
			float ties=step(.62,fract(UV.y/.625))*step(abs(UV.x-2.5),1.23);
			base=mix(texture(gravel,g).rgb*.57,base*vec3(.62,.4,.23),ties);
			if(COLOR.a<.75){
				// Old ballast and track seats, darker under each rail.
				float rail=abs(abs(UV.x-2.5)-.7175);
				float seat=1.-smoothstep(.07,.29,rail);
				vec2 grain=vec2(.39*UV.x,.384*UV.y);
				vec3 sleeper=texture(gravel,grain).rgb*vec3(.75,.49,.31);
				base=mix(base,sleeper,ties*.69)*(1.-.41*seat);
				ar=mix(texture(gravel_arm,g).rgb,ar,ties);
				n=mix(texture(gravel_n,g).rg,n,ties);
			}
			snow*=.22;
		}
	}else if(code==3. || code==6.){
		vec2 m=pos.xz/1.3;
		vec3 earth=texture(mud,m).rgb;
		vec3 scatter=texture(gravel,g).rgb;
		vec3 dry=texture(gravel_arm,g).rgb;
		float offset=UV.x-COLOR.b*8.;
		float rut=offset+.17*sin(.19*UV.y)+.26*sin(.066*UV.y)+.083*(dry.r-.7)+.21*earth.g;
		float track=code==3.?1.-smoothstep(.086,.39,abs(abs(rut)-.84)):0.;
		float sand=clamp(.18+stain*.44+(1.-dry.r)*.35+track*.38,0.,1.);
		pool=clamp(sand*(.25+track*.62+earth.g),.04,.89);
		base=mix(scatter*.89,earth,sand)*(1.-.27*pool);
		ar=mix(dry,texture(mud_arm,m).rgb,sand);
		n=mix(texture(gravel_n,g).rg,texture(mud_n,m).rg,sand);
		if(code==3. && COLOR.a<.75){
			// Loose crushed stone at the relay, silty, intermittently dry
			// wheel tracks on the two saltwater approaches.
			float coast=1.-step(.4,COLOR.a);
			float verge=smoothstep(1.12,1.98,abs(offset)+.21*stain);
			float drain=clamp((.24+.45*coast)*track+.31*verge*stain,0.,1.);
			base=mix(base,scatter*vec3(.68,.65,.58),(.14+.26*verge)*(1.-coast));
			base=mix(base,earth*vec3(.84,.74,.62),.56*drain);
			pool*=clamp(.48+drain*.7+.33*coast,0.,1.);
			ar.g=mix(ar.g,.89,verge*.52);
		}
		float depth=stain*.44+.61*dry.r+.48*scatter.g-.49*track-.23*sand;
		snow*=smoothstep(.38,.96,depth)*(code==6.?.82:.71);
	}else if(code==4.){
		base=texture(pier,t).rgb;
		ar=texture(pier_arm,t).rgb;
		n=texture(pier_n,t).rg;
		snow*=.36*max(0.,slope.y);
	}else{
		base=texture(steel,t).rgb;
		ar=texture(steel_arm,t).rgb;
		n=texture(steel_n,t).rg;
		metal=.74;
		if(code==7.){ base=vec3(.72,.24,.049); metal=.09; }
		if(code>=8.){
			vec3 enamel=code==8.?vec3(.74,.73,.62):(code==9.?vec3(.035,.137,.21):vec3(.027,.205,.148));
			base=enamel*(.81+.24*ar.r);
			ar.g=.61;
			metal=.04;
		}
		snow*=.17*max(0.,slope.y);
	}
	float wet=max(wetness*(1.-snow),1.-smoothstep(-32.66,-31.52,pos.y));
	ALBEDO=mix(base,snow_color,snow)*(1.-wet*(.21+.25*pool));
	NORMAL_MAP=vec3(n,1.);
	NORMAL_MAP_DEPTH=1.-smoothstep(70.,173.,length(VERTEX));
	AO=ar.r;
	ROUGHNESS=mix(mix(clamp(ar.g,.66,.94),.36,metal),.93,snow)*(1.-wet*(.37+pool*.39));
	if(code==1.) {
		ROUGHNESS=mix(ROUGHNESS,mix(.73,.135,smoothstep(.13,.82,pool)),wet*(1.-snow));
		// The dry aggregate is matte; only sheltered wet pockets become slick.
		ROUGHNESS=mix(ROUGHNESS,clamp(ROUGHNESS+.05*(1.-wet)-.12*wet*pool,.15,.97),salt_bridge);
		SPECULAR=mix(.31,.47,wet*pool);
	} else { SPECULAR=.5; }
	METALLIC=metal;
}
