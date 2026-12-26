extends RefCounted
## Shared, deterministic procedural surface textures. No network or asset dependencies.
static var cache: Dictionary = {}

static func apply(mat: StandardMaterial3D, kind: String) -> void:
	if not cache.has(kind):
		var noise := FastNoiseLite.new()
		noise.seed = 2237 + kind.hash() % 1000
		noise.frequency = 0.075 if kind == "concrete" else 0.16
		noise.fractal_octaves = 3
		var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
		for y in 256:
			for x in 256:
				var coarse := noise.get_noise_2d(x, y)
				var fine := noise.get_noise_2d(x * 3.1, y * 3.1)
				var value := clampf(0.84 + coarse * 0.22 + fine * 0.12, 0.45, 1.0)
				image.set_pixel(x, y, Color(value, value, value, 1.0))
		var height := image.duplicate() as Image
		height.bump_map_to_normal_map(2.0 if kind == "concrete" else 1.3)
		image.generate_mipmaps()
		height.generate_mipmaps()
		cache[kind] = [ImageTexture.create_from_image(image), ImageTexture.create_from_image(height)]
	mat.albedo_texture = cache[kind][0]
	mat.normal_enabled = true
	mat.normal_texture = cache[kind][1]
	mat.normal_scale = 0.55
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.65, 0.65, 0.65)
