shader_type spatial;
render_mode unshaded, shadows_disabled;
// Roof footprints use world XZ. Clip only the sheltered streaks, so the
// player can still see rain beyond the doorway from inside the gallery.
uniform vec4 roofs[4];
uniform vec3 streak_color : source_color = vec3(0.52, 0.62, 0.73);
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (world.y < -0.085) discard;
	if (world.y < 5.0) {
		for (int i = 0; i < 4; i++) {
			if (all(lessThan(abs(world.xz - roofs[i].xy), roofs[i].zw))) discard;
		}
	}
	ALBEDO = streak_color;
}
