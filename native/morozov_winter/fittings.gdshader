shader_type spatial;
// GLB V coordinate selects the finish. Godot imports glTF top-down, so
// compiled V is 1 minus Blender V. Both sides of the car use the same plate.
uniform sampler2D marks : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D spots : repeat_enable, filter_linear_mipmap_anisotropic;
varying flat float row;
varying vec3 body_m;
void vertex() {
	body_m = VERTEX;
	row = mod(round(MODEL_MATRIX[3].z*.125)+2.,5.);
}
void fragment() {
	float band = 1.-UV.y;
	float road_salt = texture(spots,body_m.xy*vec2(2.1,.64)+vec2(.15*row,body_m.z*.12)).r;
	float soil = smoothstep(.12,.65,road_salt)*(1.-smoothstep(.21,.78,body_m.y));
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
		float grazing = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
		float aperture = smoothstep(2.294,2.324,abs(body_m.z)+.86*max(.0,abs(body_m.x)-.652));
		vec3 optic = mix(vec3(.089,.121,.16),vec3(.497,.604,.723),aperture);
		vec3 tone = band>5. ? vec3(.27,.005,.009) : optic;
		ALBEDO = tone*(.51+flutes*.77+.38*grazing);
		METALLIC = .19;
		ROUGHNESS = .063+.052*flutes+.24*soil;
		EMISSION = tone*(.083+.29*grazing)*(.31+.8*flutes)*(1.-soil);
		CLEARCOAT = .8;
		CLEARCOAT_ROUGHNESS = .13;
	}
	ALBEDO = mix(ALBEDO,vec3(.157,.125,.095),soil*.63);
	ROUGHNESS = mix(ROUGHNESS,.68,soil*.74);
}
