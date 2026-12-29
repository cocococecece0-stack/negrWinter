shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D diff : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 shade : source_color = vec3(1.0);
uniform float light_level = 0.0;
uniform float lift = 0.0;
varying vec3 local;
void vertex() { local = VERTEX; }

void fragment() {
	// UV2 is a constant material index per face. Unwrapped UV is in metres.
	float k = round(UV2.x);
	bool metal = k == 1.0;
	bool lamp = k == 5.0;
	vec2 cell = vec2(metal || k == 4.0 ? 1.0 : 0.0,k >= 2.0 ? 1.0 : 0.0);
	float span = k < 2.0 ? 2.0 : (k == 4.0 ? 0.1 : 1.5);
	vec2 st = UV / span + vec2(0.273,0.419);
	vec2 uv = cell * 0.5 + (4.0 + 504.0 * fract(st)) / 1024.0;
	vec2 dx = dFdx(st) * 0.4921875;
	vec2 dy = dFdy(st) * 0.4921875;
	vec3 pigment = textureGrad(diff,uv,dx,dy).rgb;
	vec3 orm = textureGrad(arm,uv,dx,dy).rgb;
	vec3 stain = k == 0.0 ? vec3(0.29) + pigment * 2.65 : vec3(0.33) + pigment * 1.03;
	ALBEDO = min(COLOR.rgb * stain * shade,vec3(0.87));
	ROUGHNESS = clamp(orm.g * (metal ? 0.67 : 0.93),0.19,0.93);
	METALLIC = metal ? max(orm.b,0.73) : 0.0;
	NORMAL_MAP = textureGrad(nor_gl,uv,dx,dy).rgb;
	NORMAL_MAP_DEPTH = lamp ? 0.16 : 1.0;
	AO = (1.0 - 2.0 * min(UV2.y,1.0 - UV2.y)) * orm.r;
	if (local.y > .847 && local.y < .86) {
		float lamp_foot = smoothstep(.095,.152,distance(local.xz,vec2(.612,-.069)));
		float base = smoothstep(.15,1.0,length((local.xz-vec2(-.232,.023))*vec2(5.1,8.0)));
		AO *= .5 + .5*lamp_foot*mix(base,1.0,lift);
	}
	AO_LIGHT_AFFECT = 0.4;
	EMISSION = lamp ? COLOR.rgb * light_level : vec3(0.0);
}
