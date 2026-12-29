// Pure world-space kernel. Shared with the GPU displacement test.
vec2 brush(vec3 p, vec4 capsule) {
	vec3 d = p-capsule.xyz;
	d.y = max(abs(d.y)-.57,0.);
	float r2 = dot(d,d);
	float inside = 1.-smoothstep(.0225,.4356,r2);
	return d.xz*inversesqrt(max(.0144,r2))*inside*capsule.w;
}

// Species coefficients: blend towards the fast mode, natural frequency
// multiplier, tip flutter, contact rebound. Coefficients are constant for
// all vertices in a draw, including the equivalent distant mesh.
const vec4 FIR_RESPONSE = vec4(.09,.72,.12,.031);
const vec4 TREE_RESPONSE = vec4(.23,.94,.21,.044);
const vec4 BAMBOO_RESPONSE = vec4(.51,1.21,.16,.089);
const vec4 SHRUB_RESPONSE = vec4(.72,1.34,.31,.104);

vec2 breeze(vec3 p, vec3 root, vec4 wind, vec4 weather, vec4 form, float detail) {
	// Neighbouring roots encounter successive gust fronts. Keep the
	// large-scale phase independent of camera distance and instance order.
	float phase = dot(root.xz,vec2(.419,.307))-wind.z*2.25*form.y;
	float bend = .58+.31*sin(phase)+.11*sin(.61*phase+root.z);
	vec2 shift = wind.xy*bend;
	if (detail>0.) {
		// Long limbs lag the incoming front by radius. The finer tips
		// flutter in a different band, even at the same world-space root.
		vec3 arm = p-root;
		float lag = clamp(dot(arm.xz,arm.xz)*.087,0.,1.);
		// Loaded outer limbs trail the low frequency gust. Wet leaves
		// shed torsion sooner than the branch loses its broad deflection.
		float load_lag = weather.x*.38+weather.y*.82;
		float fork = sin(phase*.79+arm.y*1.43-lag*(1.64+load_lag));
		shift += wind.xy*(.14*detail*lag*fork);
		float flutter = sin(phase+dot(arm,vec3(3.1,1.8,2.7))-wind.z*5.7*form.y+lag*fork);
		shift += vec2(wind.y,-wind.x)*(form.z*detail*flutter*(1.-.51*load_lag));
	}
	float force = clamp(wind.w+mix(weather.z,weather.w,form.x),-.18,1.3);
	float burden = 1.-weather.x*.11-weather.y*.18;
	return shift*force*burden;
}

float branch_flex(vec3 local) {
	return smoothstep(.55,7.5,local.y)*smoothstep(.37,2.8,length(local.xz));
}
