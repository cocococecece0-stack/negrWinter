shader_type spatial;
// GLB V coordinate selects the finish. Godot imports glTF top-down, so
// compiled V is 1 minus Blender V. Both sides of the car use the same plate.
uniform sampler2D marks : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying flat float row;
void vertex() {
	row = mod(round(MODEL_MATRIX[3].z*.125)+2.,5.);
}
void fragment() {
	float band = 1.-UV.y;
	if (band<1.5) {
		vec2 st = vec2(UV.x,(9.+90.*UV.y+100.*row)/512.);
		float print_value = textureLod(marks,st,clamp(log2(max(1.,length(fwidth(st))*320.)),0.,3.)).r;
		ALBEDO = vec3(.72,.7,.655)*print_value;
		METALLIC = .16;
		ROUGHNESS = .42;
	} else if (band<3.) {
		ALBEDO = vec3(.238,.273,.305);
		METALLIC = .77;
		ROUGHNESS = .34;
	} else {
		float flutes = pow(.5+.5*cos(UV.x*206.),3.);
		flutes = mix(flutes,.36,smoothstep(.009,.036,fwidth(UV.x)));
		ALBEDO = (band>5. ? vec3(.271,.008,.013) : vec3(.267,.333,.414))*(.56+flutes*.77);
		METALLIC = .4;
		ROUGHNESS = .156+.071*flutes;
		CLEARCOAT = .8;
		CLEARCOAT_ROUGHNESS = .13;
	}
}
