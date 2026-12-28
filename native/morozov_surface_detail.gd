extends RefCounted
## Reuse existing CC0 photographic PBR inputs where available.
## Snow is baked offline. Runtime noise is reserved for fallback and wet-road breakup.
static var cache: Dictionary = {}
const PHOTO_IDS := {"asphalt": "asphalt_02", "concrete": "grey_plaster"}

# Software rasterizers decode BC7 blocks on the CPU for texture samples.
# Decode once at scene load, preserving the original mip chain and pixels.
# Hardware keeps the compressed image, including ASTC on iOS.
static func vram_plate(path: String, normal := false) -> Texture2D:
	var plate := load(path) as Texture2D
	var driver := RenderingServer.get_video_adapter_name().to_lower()
	if "llvmpipe" in driver or "swiftshader" in driver or "softpipe" in driver:
		var pixels := plate.get_image()
		if pixels and pixels.get_format()==Image.FORMAT_BPTC_RGBA and pixels.decompress()==OK:
			# Godot reconstructs tangent-space Z from XY. Keep only the
			# required channels on this uncompressed software fallback.
			if normal: pixels.convert(Image.FORMAT_RG8)
			return ImageTexture.create_from_image(pixels)
	return plate

static func apply(mat: StandardMaterial3D, kind: String) -> void:
	if kind=="snow":
		mat.albedo_texture = vram_plate("res://assets/morozov/windcrust_diff_1k.jpg")
		mat.normal_texture = vram_plate("res://assets/morozov/windcrust_nor_gl_1k.jpg",true)
		mat.normal_enabled = true
		mat.normal_scale = .48
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE*.52
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return
	if PHOTO_IDS.has(kind):
		var stem := "res://assets/" + str(PHOTO_IDS[kind])
		var albedo_path := stem + "_diff_1k.jpg"
		var normal_path := stem + "_nor_gl_1k.jpg"
		if ResourceLoader.exists(albedo_path) and ResourceLoader.exists(normal_path):
			mat.albedo_texture = load(albedo_path)
			mat.normal_texture = load(normal_path)
			mat.normal_enabled = true
			mat.normal_scale = .62
			mat.albedo_color = mat.albedo_color.lightened(.40)
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE * (.44 if kind == "asphalt" else 1.)
			if kind == "concrete":
				var arm := preload("res://assets/architecture/grey_plaster_arm_1k.jpg")
				mat.roughness_texture = arm
				mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				mat.ao_enabled = true
				mat.ao_texture = arm
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			return
	if not cache.has(kind):
		var noise := FastNoiseLite.new()
		noise.seed = 2237 + ("snow" if kind=="rain_breakup" else kind).hash() % 1000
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


# The city batch survives rapid transit. Drop winter-only bindings on exit.
# Reuse the same weakly cached 2 m Poly Haven plates as the M10 walk.
static func winter_ground(mat: ShaderMaterial, active: bool) -> void:
	if (mat.get_shader_parameter("winter_mix") != null) == active: return
	var street = load("res://native/north/street.gd")
	mat.set_shader_parameter("pressure_atlas",street._plate("res://assets/ground/winter_press.png") if active else null)
	for key in ["diff","nor_gl","arm"]:
		var suffix := "" if key=="diff" else ("_n" if key=="nor_gl" else "_arm")
		var path := "res://assets/north/asphalt_snow_%s.jpg" % key
		mat.set_shader_parameter("winter_mix"+suffix,street._plate(path) if active else null)
