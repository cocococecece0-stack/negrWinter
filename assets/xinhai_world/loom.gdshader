shader_type spatial;
// Single opaque pass. UV0 is continuous around bends. UV2 holds the swatch,
// finish flags and a separately authored amount of wear at points of contact.
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D weave : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D packed_orm : filter_linear_mipmap, repeat_disable;
uniform bool night = false;
uniform vec3 horizon : source_color = vec3(0.62,0.71,0.79);
uniform vec3 zenith : source_color = vec3(0.25,0.39,0.5);
varying flat float swatch;
varying flat float flags;
varying vec3 dye;
varying float contact;
varying float polish;
varying flat float room;

#include "res://native/environment/knot.gdshaderinc"
void vertex() {
	if (INSTANCE_CUSTOM.a<-.5) {
		vec3 arc = knot_axis(MODEL_MATRIX,TIME);
		VERTEX = turn_at_knot(VERTEX,arc);
		NORMAL = turn_at_knot(NORMAL,arc);
		TANGENT = turn_at_knot(TANGENT,arc);
		BINORMAL = turn_at_knot(BINORMAL,arc);
	}
	float code = floor(UV2.x + 0.5);
	swatch = mod(code, 16.0);
	flags = floor(code / 16.0);
	dye = COLOR.rgb;
	if (mod(flags, 2.0) > 0.5) {
		dye *= INSTANCE_CUSTOM.rgb;
	}
	contact = COLOR.a;
	room = abs(INSTANCE_CUSTOM.a);
	polish = clamp(UV2.y, 0.0, 1.0);
}

void fragment() {
	vec2 slot = vec2(mod(swatch, 4.0), floor(swatch / 4.0));
	vec2 tile_uv = flags == 6.0 ? UV * 0.5 : UV;
	vec2 q = 0.25 * (slot + 0.03125 + fract(tile_uv) * 0.9375);
	// Differentiate before fract to avoid the blurry ring at each wrap.
	vec2 du = dFdx(tile_uv) * 0.234375;
	vec2 dv = dFdy(tile_uv) * 0.234375;
	// Limit the filter footprint to the wrapped guard on either side.
	du *= min(1.0, 0.0075 / max(1e-6, length(du)));
	dv *= min(1.0, 0.0075 / max(1e-6, length(dv)));
	vec3 albedo = textureGrad(pigment, q, du, dv).rgb;
	vec3 orm = textureGrad(packed_orm, q, du, dv).rgb;
	vec3 normal_sample = textureGrad(weave, q, du, dv).xyz;
	float far_view = smoothstep(8.0, 28.0, length(VERTEX));
	float wear = polish * smoothstep(0.23, 0.76, orm.g + (1.0 - orm.r) * 1.8);
	float chips = swatch == 5.0 ? smoothstep(0.43,0.74,wear) : 0.0;
	vec3 color = dye * albedo;
	// Metallic weft remains warm even on indigo-dyed seating.
	if (swatch == 11.0) {
		color = mix(color,albedo*vec3(0.72,0.57,0.31),clamp(orm.b*1.68,0.0,0.59));
	}
	if (swatch < 3.0) {
		color = mix(color, color * vec3(1.25,1.38,1.48), wear);
	}
	color = mix(color,vec3(0.42,0.39,0.31),chips);
	ALBEDO = color;
	AO = clamp(orm.r * contact,0.0,1.0);
	AO_LIGHT_AFFECT = 0.44;
	METALLIC = max(chips, orm.b);
	ROUGHNESS = clamp(orm.g - 0.16 * wear + far_view * 0.075, 0.115, 0.98);
	NORMAL_MAP = normal_sample;
	NORMAL_MAP_DEPTH = (1.0 - far_view * 0.88) * (1.0 - wear * 0.46);
	// Opaque, backed optical elements only. The station windbreak has a
	// distinct transparent material and never enters this branch.
	if (flags == 6.0) {
		// Distance to the four supports in metres on the stone insert.
		vec2 p = abs(vec2(fract(UV.x)-0.5, UV.y-1.0));
		float d = length(p);
		float r = 0.262;
		float strength = 0.66;
		if (room < 0.5) {
			d = max(p.x, p.y*1.06);
			r = 0.296;
		} else if (room < 1.5) {
			r = 0.145;
			EMISSION = vec3(1.0,0.41,0.11)*(night ? 0.32 : 0.11)
					* (1.0-smoothstep(0.13,0.52,d));
		} else if (room < 2.5) {
			strength = 0.22;
		}
		float shade = 1.0-strength*(1.0-smoothstep(r-0.06,r+0.14,d));
		AO *= shade;
		ALBEDO *= mix(0.4,1.0,shade);
	} else if (flags >= 4.0) {
		float glint = pow(1.0 - max(0.0, dot(NORMAL,VIEW)),4.0);
		vec3 r = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
		vec3 sky = mix(horizon, zenith, smoothstep(0.0,0.78,r.y));
		EMISSION = sky * (0.055 + glint * 0.75);
		ROUGHNESS = 0.12;
	} else if (flags >= 2.0) {
		float light = night ? 2.05 : 0.82;
		float spread = 0.64 + 0.36 * max(0.0, dot(NORMAL,VIEW));
		EMISSION = color * (light * spread * contact);
	}
}
