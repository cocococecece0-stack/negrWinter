shader_type spatial;
// Finish the inside faces of the four existing wing shells. Trim and
// circulation remain in the same opaque batch as the floor.
uniform sampler2D floor_diffuse : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D floor_nor_gl : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D floor_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_diffuse : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_nor_gl : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float span;
uniform bool shop;
varying flat float flooring;
varying vec2 metres;
varying vec3 pos;

void vertex() {
	pos = VERTEX;
	flooring = float(NORMAL.y>.9 && pos.y<.1);
	vec3 axis = abs(NORMAL.y)>.9 ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	TANGENT = normalize(cross(axis,NORMAL));
	BINORMAL = cross(NORMAL,TANGENT);
	metres = vec2(dot(pos,TANGENT),-dot(pos,BINORMAL));
}

void fragment() {
	vec3 tint = COLOR.rgb*COLOR.rgb;
	vec3 orm;
	vec3 normal;
	vec3 surface;
	if (flooring>.5) {
		vec2 tile = metres/span;
		orm = texture(floor_arm,tile).rgb;
		surface = texture(floor_diffuse,tile).rgb;
		normal = texture(floor_nor_gl,tile).rgb;
		surface *= shop ? vec3(.53,.49,.45) : vec3(1.34,1.23,1.11);
		orm.g = (shop ? .23 : .41)+.19*orm.g;
	} else {
		orm = texture(wall_arm,metres).rgb;
		surface = tint*(.47+1.2*texture(wall_diffuse,metres).rgb);
		normal = texture(wall_nor_gl,metres).rgb;
		orm.g = .71+.18*orm.g;
	}
	vec2 edges = vec2(3.875,3.375)-abs(pos.xz);
	float contact = flooring>.5 ? min(edges.x,edges.y) : mod(pos.y,3.15);
	float cavity = .55+.45*smoothstep(.0,.32,contact);
	ALBEDO = surface*(.81+.19*cavity);
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = 1.09*(1.-smoothstep(8.,22.,length(VERTEX)));
	AO = orm.r*cavity;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
}
