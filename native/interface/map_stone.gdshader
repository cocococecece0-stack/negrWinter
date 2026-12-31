shader_type spatial;
render_mode unshaded, fog_disabled;
void fragment(){
	// Offline-reduced, actual masonry; palette and facet illumination are baked.
	ALBEDO=OUTPUT_IS_SRGB?COLOR.rgb:pow(max(COLOR.rgb,vec3(0.)),vec3(2.2));
}
