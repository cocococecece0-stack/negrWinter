shader_type spatial;
render_mode unshaded, fog_disabled;
varying vec3 pigment;

void vertex() {
	// Single directional key and cool sky fill, in model space. The three
	// canonical shapes are never rotated, so no shadow map or probes are needed.
	vec3 normal = normalize(NORMAL / vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz)));
	float sun = max(0.0, dot(normal, normalize(vec3(-0.59,0.74,0.32))));
	vec3 fill = vec3(0.43,0.50,0.57) + max(0.0,normal.y)*0.13;
	pigment = pow(COLOR.rgb,vec3(2.2)) * (fill + sun * vec3(0.73,0.66,0.57));
}
void fragment() {
	ALBEDO = pigment;
}
