shader_type spatial;
render_mode cull_disabled;
uniform vec4 profile;
uniform vec4 curve;
uniform vec3 pivot;
uniform float rise;
uniform mat3 joint;
void vertex() {
	// Bend the rubber and its carrier in chassis coordinates after rotation.
	// Keep cross-section depth by subtracting the depth of the neutral plane.
	vec3 p=joint*VERTEX;
	float x=p.x+pivot.x;
	float u=x*x;
	float h=p.y;
	float z=dot(profile,vec4(1.,h,h*h,h*h*h))+u*dot(curve,vec4(1.,h,h*h,u));
	VERTEX+=transpose(joint)*vec3(0.,0.,z-.019-pivot.z-rise*h);
}
void fragment() {
	ALBEDO=vec3(.018,.022,.024);
	ROUGHNESS=.75;
}
