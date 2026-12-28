// 960 usable texels per 1024 tile. Gradients come from unwrapped metre UVs.
// Keep the filter footprint inside the repeated margin, including on the
// half-resolution ARM. Beyond it, converge on the tile's own 1x1 mean.
struct PlateUV {
	vec2 st;
	vec2 dx;
	vec2 dy;
	vec2 centre;
	float mean;
};

PlateUV plate_grad(vec2 continuous_uv, int cell, vec2 grad_x, vec2 grad_y) {
	vec2 base = vec2(float(cell & 1),float((cell >> 1) & 1)) * .5;
	vec2 dx = grad_x * .46875;
	vec2 dy = grad_y * .46875;
	float rho = max(length(dx),length(dy));
	// A 32 px gutter accepts a 24 px footprint. Previously any long
	// axis beyond 16 px began to erase even a well-resolved short axis.
	float limit = min(1.,.0117/max(.000001,rho));
	return PlateUV(base + .015625 + .46875*fract(continuous_uv),dx*limit,dy*limit,
		base+.25,smoothstep(.014,.048,rho));
}

PlateUV plate_uv(vec2 continuous_uv, int cell) {
	return plate_grad(continuous_uv,cell,dFdx(continuous_uv),dFdy(continuous_uv));
}

vec3 plate_colour(sampler2D image, PlateUV addr) {
	vec3 base = textureGrad(image,addr.st,addr.dx,addr.dy).rgb;
	if (addr.mean>0.) base = mix(base,textureLod(image,addr.centre,9.).rgb,addr.mean);
	return base;
}

vec3 plate_detail(sampler2D image, PlateUV addr) {
	return textureGrad(image,addr.st,addr.dx,addr.dy).rgb;
}

// Screen-space integration of a narrow stripe, in the units of the surface.
// Reduces its coverage rather than making joints ever wider at a distance.
float joint_coverage(float distance_to_line, float radius, float footprint) {
	float w = max(.0001,footprint*.5);
	return clamp((radius+w-distance_to_line)/(2.*w),0.,min(1.,radius/w));
}

float lot_noise(vec3 id) {
	vec3 q = fract(id*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
