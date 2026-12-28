shader_type spatial;
// One opaque pass for Morozov fittings only. The OBJ contains UVs in
// metres, in 32-metre strips, and an sRGB tint per vertex.
#include "res://native/morozov_facades/atlas.gdshaderinc"
uniform bool m10 = false;
uniform sampler2D plate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plate_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plate_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D timber_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D timber_arm : filter_linear_mipmap, repeat_disable;
uniform sampler2D cover_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cover_nor_gl : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cover_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D cement : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cement_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cement_arm : filter_linear_mipmap, repeat_enable;
uniform sampler2D spots : filter_linear_mipmap, repeat_enable;
uniform vec4 enamel : source_color = vec4(.15,.32,.38,1.);
uniform sampler2D town : source_color, filter_linear_mipmap, repeat_enable;
uniform float night = -1.;
uniform bool estate = false;
uniform bool coach = false;
uniform sampler2D die_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D die_orm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool per_container = false;
uniform float service_power = 1.;
varying flat float kind;
varying vec3 base_color;
varying float height;

void vertex() {
	kind = floor(UV.x/32.);
	UV.x -= 32.*kind+16.;
	base_color = kind==11. ? enamel.rgb : COLOR.rgb*COLOR.rgb;
	if (per_container && kind==11.) {
		base_color = INSTANCE_CUSTOM.rgb;
		// Self-occlusion in the pressed ribs and under the rolled angle.
		float corrugation = abs(NORMAL.x)>.75 && abs(VERTEX.z)<5.87 ?
				smoothstep(1.42,1.474,abs(VERTEX.x)) : 1.;
		base_color *= (.72+.28*corrugation)*(.76+.24*smoothstep(0.,.48,VERTEX.y));
	}
	height = VERTEX.y;
}

void fragment() {
	vec3 color = base_color;
	vec3 n = vec3(.5,.5,1.);
	vec3 light = vec3(0.);
	float occ = 1.;
	float rough = .52;
	float metal = 0.;
	float detail = 1.-smoothstep(12.,35.,length(VERTEX));
	if (kind==8.) {
		// A single frosted lamp envelope. The nearby socket lights are pooled by street_stream.
		light = color*1.52*service_power;
		rough = .33;
	} else if (kind==5. && m10) {
		PlateUV addr = plate_uv(UV/2.1023,3);
		vec3 orm = textureGrad(cement_arm,addr.st,addr.dx,addr.dy).rgb;
		vec3 stone = textureGrad(cement,addr.st,addr.dx,addr.dy).rgb;
		n = textureGrad(cement_normal,addr.st,addr.dx,addr.dy).rgb;
		float spray = texture(spots,UV*vec2(.67,.26)).r;
		float wet = 1.-smoothstep(.0,.53,height-.25*spray);
		color = stone*(.59+color*.65)*(1.-.57*wet);
		rough = mix(.7+.19*orm.g,.41+.18*orm.g,wet);
		occ = orm.r*(1.-.27*wet);
		metal = orm.b;
	} else if (kind==5.) {
		// Chipped cast concrete with a dusty plaster coat. Exposed mineral
		// and trapped dust use the scan's luminance as their blend mask.
		vec2 uv = UV*.53;
		vec3 chips = texture(cement,uv).rgb;
		vec2 arm = texture(cement_arm,UV).rg;
		float sand = smoothstep(.17,.59,chips.g);
		float damp = 1.-smoothstep(-.06,.32,height);
		color *= mix(.64+.61*chips,vec3(1.26*arm.r),.31*sand);
		color *= 1.-.29*damp;
		rough = clamp(.61+.3*arm.g+.09*(1.-sand)-.19*damp,.48,.96);
		occ = arm.r*(.74+.26*sand);
		n = texture(cement_normal,uv).rgb;
	} else if (kind==6.) {
		// Opaque safety glass over a dark cavity. Micro-scratches and
		// mineral deposits soften highlights without a screen texture.
		float marks = texture(spots,UV*.8).r;
		vec3 sky = (INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz;
		float fresnel = pow(1.-max(dot(VIEW,NORMAL),0.),4.);
		color *= .43+.73*smoothstep(-.32,.64,sky.y);
		color += vec3(.14,.2,.25)*(fresnel+.137*marks*detail);
		rough = .193+.251*marks;
		if (night>=0.) {
			// Intersect the reflected ray with the block around the stop.
			// Move the virtual eye along the kerb without a second viewport.
			vec3 point = (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
			vec2 grid = mod(point.xz+50.,100.)-50.;
			vec3 eye = vec3(grid.x,point.y-1.65,grid.y-29.);
			vec3 hit = (vec3(18.,12.,24.)-sign(sky)*eye)/max(abs(sky),vec3(.001));
			sky = normalize(eye+sky*max(.1,min(hit.x,min(hit.y,hit.z))));
			vec2 st = vec2(atan(sky.z,sky.x)*.159155+.5,.25-asin(clamp(sky.y,-.99,.99))*.159155);
			st.y = clamp(st.y,.038,.462)+.5*night;
			vec3 image = textureLod(town,st,1.15+2.3*marks+(1.-detail)*1.8).rgb;
			float runoff = texture(spots,UV*vec2(2.4,.31)).r;
			float frost = (1.-smoothstep(.39,1.19,height+.27*marks-.25*runoff))*detail;
			float band = 1.-smoothstep(.008,.022+fwidth(height),abs(height-1.34));
			image = mix(image,vec3(.73,.62,.35),band*.67);
			n.xy += (vec2(marks,runoff)-.4)*.045*detail;
			color = mix(color*.37,image*vec3(.52,.67,.73),.41+.38*fresnel);
			color = mix(color,vec3(.32,.41,.45),frost*.56);
			light = image*(.15+.32*fresnel)*(1.-.73*frost);
			rough += .36*frost+.152*runoff;
			if (m10) {
				PlateUV addr = plate_uv(UV/1.6,3);
				vec3 orm = textureGrad(timber_arm,addr.st,addr.dx,addr.dy).rgb;
				vec3 pane = textureGrad(timber,addr.st,addr.dx,addr.dy).rgb;
				n = textureGrad(timber_normal,addr.st,addr.dx,addr.dy).rgb;
				color *= .81+.48*pane.g;
				rough = .051+.06*orm.g+.32*frost+.16*runoff;
				occ = orm.r;
				metal = orm.b*.017;
			}
		}
	} else if (kind==10.) {
		rough = .79;
		if (coach) {
			vec3 packed = texture(die_orm,UV).rgb;
			n = texture(die_gl,UV).rgb;
			occ = packed.r;
			rough = clamp(.19+.5*packed.g,.28,.65);
			metal = packed.b;
			color = enamel.rgb;
		}
	} else if (kind==3.) {
		// The grain, scuffed stain, normals and roughness use the same
		// four UV islands of the photographed tabletop atlas.
		vec3 arm = texture(timber_arm,UV).rgb;
		vec3 grain = texture(timber,UV).rgb;
		vec3 grain_tint = clamp(grain*vec3(2.13,5.72,11.12),vec3(.28),vec3(1.68));
		color *= mix(vec3(1.),grain_tint,detail);
		// Weathering greys the softer fibres between the latewood bands.
		float grey = dot(color,vec3(.27,.57,.16));
		color = mix(color,vec3(grey),.13+.24*arm.g);
		n = texture(timber_normal,UV).rgb;
		occ = arm.r;
		rough = clamp(.21+.68*arm.g,.36,.84);
	} else if (kind==4.) {
		vec2 uv = UV*.5;
		vec2 arm = texture(cover_arm,uv).rg;
		n = texture(cover_nor_gl,uv).rgb;
		color *= .52+.68*texture(cover_diff,uv).rgb;
		occ = arm.r;
		rough = clamp(.45+.51*arm.g,.67,.95);
	} else {
		vec2 uv = UV*.4;
		vec3 arm = texture(plate_arm,uv).rgb;
		vec3 scan = texture(plate,uv).rgb;
		n = texture(plate_normal,uv).rgb;
		float dirt = 1.-smoothstep(.0,.54,height);
		float wear = smoothstep(.49,.78,arm.g+.29*(1.-arm.r)+.083*dirt);
		if (per_container && kind==11.) {
			// Re-use the photographed pitting to break up drip trails.
			vec3 pits = texture(plate,uv*vec2(2.87,.67)+vec2(.43,.032)).rgb;
			float oxide = smoothstep(.002,.056,pits.r-.46*pits.b);
			wear = max(wear,oxide*(.48+.52*dirt));
			color *= mix(1.,.71+clamp(5.*pits.g,.05,.83),detail);
		}
		float bare = kind==1. ? .86 : (kind==2. ? .49 : .025);
		float rust = kind==1. ? .12 : kind==2. || per_container ? .81 : .39;
		occ = arm.r;
		rough = clamp(.21+.69*arm.g+.11*dirt,.24,.91);
		metal = bare*(1.-wear);
		color *= mix(1.,clamp(.62+scan.g*5.1,.38,1.78),detail);
		if (kind==7.) {
			metal = 0.;
			rough = .62+.18*arm.g;
		} else {
			color = mix(color,vec3(.26,.083,.034)*occ,wear*rust*detail);
			color *= 1.-.24*dirt;
		}
	}
	if ((coach || estate) && (kind==11. || kind==0.)) {
		float filth = 1.-smoothstep(.25,1.12,height+.3*(occ-.7));
		color = mix(color,vec3(.195,.164,.133)*occ,.37*filth);
		rough = .168+.129*rough+.33*filth;
		metal = .13;
	}
	if (estate && kind==11.) {
		float crust = texture(spots,UV*vec2(1.7,.37)).r;
		float salt = smoothstep(.24,.67,crust)*(1.-smoothstep(.23,.67,height));
		color = mix(color,vec3(.42,.423,.401),.51*salt);
		rough = clamp(.178+.09*crust+.47*salt,.158,.81);
		metal = .19;
	}
	if (m10 && kind==2.) {
		PlateUV addr = plate_uv(UV*.5,1);
		vec3 orm = textureGrad(timber_arm,addr.st,addr.dx,addr.dy).rgb;
		float patina = smoothstep(.31,.84,.5*orm.g+.83*(1.-occ)+.22*(1.-smoothstep(.0,.7,height)));
		color = mix(color,textureGrad(timber,addr.st,addr.dx,addr.dy).rgb,patina);
		n = mix(n,textureGrad(timber_normal,addr.st,addr.dx,addr.dy).rgb,patina);
		rough = mix(rough,.8+.15*orm.g,patina);
		metal = mix(metal,orm.b*.08,patina);
		occ *= mix(1.,orm.r,patina);
	}
	ALBEDO = color;
	AO = mix(1.,occ,detail);
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = detail*(coach && kind==10. ? 1. : kind==7. ? .13 : m10 ? (kind==6. ? .21 : 1.13) : .53);
	EMISSION = light;
}
