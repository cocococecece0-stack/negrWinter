// Pure world-space kernel. Shared with the GPU displacement test.
vec2 brush(vec3 p, vec4 capsule) {
	vec3 d = p-capsule.xyz;
	d.y = max(abs(d.y)-.57,0.);
	float r2 = dot(d,d);
	float inside = 1.-smoothstep(.0225,.4356,r2);
	return d.xz*inversesqrt(max(.0144,r2))*inside*capsule.w;
}

vec2 breeze(vec3 p, vec3 root, vec4 wind, float flex, float detail) {
	// No instance indices: streamed and regrouped LODs share the same phase.
	float phase = dot(root.xz,vec2(.419,.307))+wind.z*2.25;
	float bend = .61+.27*sin(phase)+.12*sin(.61*phase+root.z);
	vec2 shift = wind.xy*bend;
	if (detail>0.) {
		float flutter = sin(phase+dot(p-root,vec3(3.1,1.8,2.7))+wind.z*5.7);
		shift += vec2(wind.y,-wind.x)*(.24*detail*flutter);
	}
	return shift*wind.w*flex;
}

float branch_flex(vec3 local) {
	return smoothstep(.55,7.5,local.y)*smoothstep(.37,2.8,length(local.xz));
}
