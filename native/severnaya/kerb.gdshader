shader_type spatial;
#include "res://native/morozov_facades/atlas.gdshaderinc"
uniform sampler2D slab_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D slab_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D slab_arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D snow_diffuse : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_nor_gl : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float frost = .36;
varying vec3 p;
varying vec2 st;
varying float up;
void vertex() {
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 size_m = vec3(.18,.17,1.95);
	vec3 n = normalize(NORMAL/size_m);
	up = n.y;
	vec3 tangent = abs(n.z)>.8 ? vec3(sign(n.z),0.,0.) : vec3(0.,0.,-1.);
	vec3 vertical = cross(n,tangent);
	TANGENT = tangent;
	BINORMAL = vertical;
	st = vec2(dot(p,tangent),-dot(p,vertical));
}
void fragment() {
	PlateUV a = plate_uv(st/2.1023,3);
	vec3 stone = plate_colour(slab_diffuse,a);
	vec3 normal = plate_detail(slab_nor_gl,a);
	vec3 orm = plate_detail(slab_arm,a);
	vec2 uv = p.xz*.5;
	vec3 powder = texture(snow_diffuse,uv).rgb;
	float seam = 1.-smoothstep(.024,.077,abs(mod(p.z+1.,2.)-1.));
	float dirty = 1.-smoothstep(-.087,.032,p.y+.023*(orm.r-.57));
	float rim = smoothstep(.01,.047,p.y+.051*(powder.r-.61));
	float cover = rim*smoothstep(.13,.85,up)*clamp(.52+.54*frost-.48*seam,.0,1.);
	vec3 ice = texture(snow_arm,uv).rgb;
	normal = mix(normal,texture(snow_nor_gl,uv).rgb,cover);
	ALBEDO = mix(stone*mix(vec3(.87,.89,.93),vec3(.39,.302,.245),dirty),powder,cover);
	ROUGHNESS = mix(.71+.19*orm.g-.27*dirty,.85+.13*ice.g,cover);
	METALLIC = mix(orm.b,ice.b,cover);
	AO = mix(orm.r,ice.r,cover)*(1.-.33*seam-.29*dirty);
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = 1.2*(1.-smoothstep(6.,18.,length(VERTEX)));
}
