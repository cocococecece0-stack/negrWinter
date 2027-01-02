extends RefCounted
## Reuse existing CC0 photographic PBR inputs where available.
## Snow is baked offline. Runtime noise is reserved for fallback and wet-road breakup.
static var cache: Dictionary = {}
const PHOTO_IDS := {"asphalt": "asphalt_02", "concrete": "streets/concrete_slab_wall_02"}

# Software rasterizers decode BC7 blocks on the CPU for texture samples.
# Decode once at scene load, preserving the original mip chain and pixels.
# Hardware keeps the compressed image, including ASTC on iOS.
static var decoded := {}

static func vram_plate(path: String, normal := false, occlusion_roughness := false) -> Texture2D:
	# A weak cache avoids pinning plates from earlier cities. A greyscale
	# roughness/occlusion pair can omit the unused metallic channel on CPU.
	var key := path+("#rg" if normal or occlusion_roughness else "#rgba")
	if decoded.has(key):
		var resident = decoded[key].get_ref()
		if resident: return resident
	var plate := preload("res://native/core/packs/district.gd").texture(path)
	# llvmpipe has no hardware BC7 filtering. Even the one-off cabinet
	# must be decoded here: sampling compressed blocks per fragment can
	# dominate a whole frame. Govern memory through visibility instead.
	var driver := RenderingServer.get_video_adapter_name().to_lower()
	if "llvmpipe" in driver or "swiftshader" in driver or "softpipe" in driver:
		var pixels := plate.get_image()
		if pixels and pixels.get_format()==Image.FORMAT_BPTC_RGBA and pixels.decompress()==OK:
			# Godot reconstructs tangent-space Z from XY. Keep only the
			# required channels on this uncompressed software fallback.
			if normal or occlusion_roughness: pixels.convert(Image.FORMAT_RG8)
			var image := ImageTexture.create_from_image(pixels)
			decoded[key] = weakref(image)
			return image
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
			mat.albedo_texture = vram_plate(albedo_path)
			mat.normal_texture = vram_plate(normal_path,true)
			mat.normal_enabled = true
			mat.normal_scale = .62
			mat.albedo_color = mat.albedo_color.lightened(.40)
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3.ONE * (.44 if kind == "asphalt" else 1.)
			if kind == "concrete":
				var arm := vram_plate(stem+"_arm_1k.jpg",false,true)
				mat.uv1_scale = Vector3.ONE/2.1023
				mat.normal_scale = .86
				mat.albedo_color = mat.albedo_color.lightened(.22)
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
# The raised M10 walkway also binds this exact set, via the existing weak cache.
static func winter_ground(mat: ShaderMaterial, active: bool) -> void:
	if (mat.get_shader_parameter("ground_ch") != null) == active: return
	var street = load("res://native/north/street.gd")
	for key in ["ground_ch","ground_xyar","pressure_atlas"]:
		var name: String = "winter_press" if key=="pressure_atlas" else key
		mat.set_shader_parameter(key,street._plate("res://assets/ground/%s.png" % name) if active else null)


static func city_ground(city, active: bool, frost: float) -> void:
	winter_ground(city.basic,active)
	if (city.basic.get_shader_parameter("ice_town")!=null)!=active:
		var north = load("res://native/north/street.gd")
		city.basic.set_shader_parameter("yard_orm",vram_plate("res://assets/pbr_library/asphalt_02_arm_1k.jpg",false,true) if active else null)
		for plate in ["winter","winter_surface"]:
			city.basic.set_shader_parameter(plate,vram_plate("res://assets/two_city_v5/"+plate+".png") if active else null)
		city.basic.set_shader_parameter("aggregate_scan",vram_plate("res://assets/morozov_v3/road.png") if active else null)
		city.basic.set_shader_parameter("ice_town",north._plate("res://assets/morozov/facades/reflection.svg") if active else null)
	var bank: MultiMeshInstance3D = city.get_node_or_null("MorozovSnowBanks")
	# Replace just the two original 4 x 42 m starter slabs. They have
	# their own MultiMesh. Keep the shared concrete material untouched.
	var street = city.scene.get_node("WinterStreet")
	for child in street.get_children():
		if child is MultiMeshInstance3D:
			if active and child.material_override==street.materials.concrete:
				child.material_override = load("res://native/morozov_walk_surface.gd").new(street,true)
			elif not active and child.material_override.get_script()==load("res://native/morozov_walk_surface.gd"):
				child.material_override = street.materials.concrete
	var dressing := city.scene.get_node("StreetDressing") as Node3D
	if not active:
		dressing.get_node("CurbSnow").material_override = street.materials.snow
		dressing.get_node("CurbIce").material_override = street.materials.ice
		if bank:
			city.remove_child(bank)
			bank.queue_free()
		return
	if not bank:
		bank = preload("res://native/morozov_bank.gd").new(city.basic)
		city.add_child(bank)
	bank.material_override.set_shader_parameter("frost",frost)
	dressing.get_node("CurbSnow").material_override = bank.material_override
	dressing.get_node("CurbIce").material_override = bank.material_override
