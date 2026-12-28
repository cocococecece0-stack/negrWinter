// Bounded perspective rays against the current opaque pass. The depth copy is
// reverse-Z on RD renderers. No history, baked skyline or second scene camera.
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;

// Never carry undefined HDR samples into another part of the viewport.
vec4 xh_radiance(vec2 uv, float weight) {
	vec3 rgb = textureLod(scene_color,uv,0.).rgb;
	if (any(isnan(rgb)) || any(isinf(rgb))) return vec4(0.);
	return vec4(clamp(rgb,vec3(0.),vec3(16.)),weight);
}

#ifndef XH_COLOR_ONLY
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

float view_distance(vec2 uv, vec2 projection_z) {
	float sample_z = textureLod(scene_depth, uv, 0.).r;
	return projection_z.y / max(.000001, projection_z.x + sample_z);
}

vec4 reflected_scene(vec3 origin, vec3 ray, mat4 projection, bool fine) {
	if (ray.z > -.035) return vec4(0.);
	vec2 projection_z = vec2(projection[2].z, projection[3].z);
	vec4 from = projection * vec4(origin, 1.);
	vec4 along = projection * vec4(ray, 0.);
	float advance = clamp(-origin.z * .095, .26, 1.65);
	float growth = fine ? 1.29 : 1.57;
	float front = .035;
	float back = front;
	vec2 uv = vec2(0.);
	float gap = 0.;
	int count = fine ? 17 : 10;
	for (int i = 0; i < count; i++) {
		back = min(front + advance, fine ? 105. : 64.);
		vec4 q = from + along * back;
		uv = q.xy * (.5 / q.w) + .5;
		if (max(abs(uv.x-.5), abs(uv.y-.5)) >= .499) return vec4(0.);
		gap = q.w - view_distance(uv, projection_z);
		if (gap >= 0.) break;
		if (back >= 64. && !fine) return vec4(0.);
		front = back;
		advance *= growth;
	}
	if (gap < 0.) return vec4(0.);
	// Refine first contact. A large residual denotes a disocclusion or
	// unrelated foreground object, e.g. the player's side of a railing.
	int refinements = fine ? 4 : 2;
	for (int j = 0; j < refinements; j++) {
		float mid = .5 * (front + back);
		vec4 q = from + along * mid;
		vec2 probe = q.xy * (.5 / q.w) + .5;
		float error = q.w - view_distance(probe, projection_z);
		if (error >= 0.) {
			back = mid;
			uv = probe;
			gap = error;
		} else {
			front = mid;
		}
	}
	float tolerance = .12 + .008 * back + (back - front) * -ray.z;
	float valid = 1. - smoothstep(tolerance, 1.8 * tolerance, gap);
	vec2 border = min(uv, 1. - uv);
	valid *= smoothstep(.004, .063, min(border.x, border.y));
	valid *= smoothstep(.12, .38, back);
	return xh_radiance(uv,valid);
}

#endif

// Local parallax correction when the depth resolve is absent (notably 2x
// MSAA on some Mobile adapters). This still samples this frame's opaque
// geometry. The bounds only select a travel distance, never a pixel colour.
vec4 project_scene(vec3 origin, vec3 ray, mat4 projection, float travel) {
	vec4 q = projection * vec4(origin + ray*travel, 1.);
	if (q.w <= .1) return vec4(0.);
	vec2 uv = q.xy * (.5 / q.w) + .5;
	vec2 border = min(uv, 1. - uv);
	float edge = smoothstep(-.005,.033,min(border.x,border.y));
	return xh_radiance(uv,edge);
}
