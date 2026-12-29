shader_type spatial;
uniform sampler2D panel : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform vec3 paint : source_color;
uniform float roll;
uniform float turn;
uniform float wheel_angle;
uniform float braking;
uniform float reverse;
uniform float snow;
uniform float rain;
varying vec3 p;
varying vec3 tag;
void vertex() {
	p = VERTEX;
	tag = COLOR.rgb;
	if (tag.g+tag.b>.5 && (tag.r>.1 || min(tag.g,tag.b)>.1)) tag = vec3(1.,0.,0.);
	if (max(tag.g,tag.b)>.6) {
		vec2 pivot = vec2(.4277,tag.g>tag.b ? -1.4327 : 1.3523);
		mat2 axle = mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)));
		VERTEX.yz = pivot + axle*(VERTEX.yz-pivot);
		NORMAL.yz = axle*NORMAL.yz;
		TANGENT.yz = axle*TANGENT.yz;
		if(tag.g>.6) {
			vec2 hub = vec2(sign(p.x)*.917,pivot.y);
			mat2 yaw = mat2(vec2(cos(wheel_angle),-sin(wheel_angle)),vec2(sin(wheel_angle),cos(wheel_angle)));
			VERTEX.xz = hub + yaw*(VERTEX.xz-hub);
			NORMAL.xz = yaw*NORMAL.xz;
			TANGENT.xz = yaw*TANGENT.xz;
		}
	}
}
void fragment() {
	vec3 base = texture(panel,UV).rgb;
	bool wheel = max(tag.g,tag.b)>.6;
	bool glazing = max(tag.r,max(tag.g,tag.b))<.18;
	vec2 uv = (abs(p.x)>1.0 ? vec2(p.z,-p.y) : vec2(p.x,p.z-p.y))*.4;
	vec3 arm = texture(orm,uv).rgb;
	float enamel = smoothstep(.28,.74,base.g)*step(.8,tag.r);
	float stripe = 1.-smoothstep(.06,.077,abs(p.y-1.28));
	vec3 coat = mix(paint,vec3(.84,.50,.095),stripe);
	vec3 dirt = vec3(.12,.103,.087);
	float skirt = (1.-smoothstep(.32,.91,p.y))*arm.g;
	ALBEDO = mix(max(base,vec3(.014)),coat,enamel);
	ALBEDO = mix(ALBEDO,dirt,skirt*.45*enamel);
	ROUGHNESS = mix(.71,.18+.12*arm.g,enamel)+.15*skirt;
	METALLIC = enamel*(.28+.13*arm.b);
	AO = mix(1.,arm.r,enamel);
	NORMAL_MAP = texture(grain,uv).rgb;
	NORMAL_MAP_DEPTH = .38*enamel;
	if (wheel) {
		float hub = smoothstep(.023,.095,base.g);
		ROUGHNESS = mix(.855,.31,hub);
		METALLIC = hub*.71;
	} else if (glazing) {
		ALBEDO = vec3(.045,.101,.132);
		ROUGHNESS = .097;
		METALLIC = .43;
	} else if(tag.r<.73) {
		ALBEDO = vec3(.023,.028,.034);
		ROUGHNESS = .59;
	} else {
		float cap = snow*smoothstep(2.41,2.57,p.y);
		ALBEDO = mix(ALBEDO,vec3(.61,.70,.76),cap);
		ROUGHNESS = mix(ROUGHNESS-rain*enamel*.05,.93,cap);
		float rear = step(2.30,p.z)*step(.17,base.r-base.g);
		float front = step(p.z,-2.34)*step(.29,base.r)*step(.12,base.r-base.b);
		EMISSION = rear*vec3(1.,.034,.012)*(.6+braking*2.4)+front*vec3(1.8,1.6,1.36);
		EMISSION += vec3(3.1,.73,.03)*turn*step(p.x,-.55)*max(rear,front);
		EMISSION += reverse*rear*vec3(1.2);
	}
}
