shader_type spatial;
// One opaque pass for Morozov fittings only. The OBJ contains UVs in
// metres, in 32-metre strips, and an sRGB tint per vertex.
uniform sampler2D plate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plate_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plate_arm : filter_linear_mipmap, repeat_enable;
uniform vec4 enamel : source_color = vec4(.15,.32,.38,1.);
uniform float service_power = 1.;
varying flat float kind;
varying vec3 base_color;
varying float height;

void vertex() {
	kind = floor(UV.x/32.);
	UV.x -= 32.*kind+16.;
	base_color = kind==11. ? enamel.rgb : COLOR.rgb*COLOR.rgb;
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
		// A single frosted lamp envelope. No additive geometry or local lights.
		light = color*1.52*service_power;
		rough = .33;
	} else if (kind==4.) {
		rough = .89;
	} else {
		vec2 uv = UV*.4;
		vec3 arm = texture(plate_arm,uv).rgb;
		vec3 scan = texture(plate,uv).rgb;
		n = texture(plate_normal,uv).rgb;
		float dirt = 1.-smoothstep(.0,.54,height);
		float wear = smoothstep(.49,.78,arm.g+.29*(1.-arm.r)+.083*dirt);
		float bare = kind==1. ? .86 : kind==2. ? .49 : .025;
		float rust = kind==1. ? .12 : kind==2. ? .81 : .39;
		occ = arm.r;
		rough = clamp(.21+.69*arm.g+.11*dirt,.24,.91);
		metal = bare*(1.-wear);
		color *= mix(1.,clamp(.46+scan.g*3.7,.38,1.78),detail);
		if (kind==7.) {
			metal = 0.;
			rough = .62+.18*arm.g;
		} else {
			color = mix(color,vec3(.26,.083,.034)*occ,wear*rust*detail);
			color *= 1.-.24*dirt;
		}
	}
	ALBEDO = color;
	AO = mix(1.,occ,detail);
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = detail*(kind==7. ? .13 : .53);
	EMISSION = light;
}
