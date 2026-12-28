extends "res://native/tests/test_aurelia.gd"
## Run on a disposable user data directory, optionally with quality=2 in tide.cfg.
const Quality = preload("res://native/quality.gd")

func _run():
	clear_slot()
	enter()
	var air: Environment = demo.weather_environment.environment
	# Both cities use the same cloud photograph, with different weather tints.
	var previous_cover: Texture2D = air.sky.sky_material.sky_cover
	var previous_tint: Color = air.sky.sky_material.sky_cover_modulate
	var previous_white := air.tonemap_agx_white
	assert(previous_cover==load("res://assets/morozov_winter/overcast.png"))
	var previous_mode := air.tonemap_mode
	var previous_fog := air.fog_mode
	var previous_bias: float = demo.weather_sun.shadow_bias
	var renderer := RenderingServer.get_current_rendering_method()
	var selected: int = city.Visual.selected()
	var mobile: bool = city.Visual.mobile()
	var lighting = preload("res://native/xinhai_sky.gd")
	assert(not lighting.atlas_fits(256,64))
	assert(lighting.atlas_fits(128,8))
	var advanced := selected==Quality.ULTRA and not mobile and renderer=="forward_plus" and lighting.local_probe_allowed()
	var cheap := selected==Quality.FAST or renderer=="gl_compatibility"
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send"},true)
	assert(city.travel(9))
	p.set_physics_process(false)
	var visit = city.line.get_node("Surfaces")
	for mode in [0,2,3,1]:
		city.line.sky.select(mode)
		await process_frame
		await process_frame
		assert(air.tonemap_mode==Environment.TONE_MAPPER_AGX and air.fog_mode==Environment.FOG_MODE_DEPTH)
		assert(air.fog_depth_begin>=21. and air.fog_density<.73)
		assert(air.sky.sky_material.sky_cover==city.line.sky.clouds)
		assert(is_instance_valid(city.line.sky.capture)==advanced)
		assert(is_instance_valid(visit.edges)==(not cheap))
		if cheap:
			assert(not visit.film and not air.ssr_enabled)
			assert(city.canal.water.shader.resource_path.ends_with("water_fast.gdshader"))
		if renderer=="mobile":
			assert(not air.ssr_enabled and not air.ssao_enabled and not air.ssil_enabled)
		if visit.film and mode==3:
			for z: float in [-300.,300.,0.]:
				visit.film.follow(Vector3(12024.,1.5,z),true)
				assert(visit.film.decks[0].visible==(z<0.))
				assert(visit.film.decks[1].visible==(z>0.))
	assert(city.travel(8))
	await process_frame
	await process_frame
	assert(not is_instance_valid(visit))
	assert(air.tonemap_mode==previous_mode and air.fog_mode==previous_fog)
	assert(is_equal_approx(previous_bias,demo.weather_sun.shadow_bias))
	assert(air.sky.sky_material.sky_cover==previous_cover)
	assert(air.sky.sky_material.sky_cover_modulate.is_equal_approx(previous_tint))
	assert(is_equal_approx(air.tonemap_agx_white,previous_white))
	assert(city.travel(0))
	await process_frame
	assert(air.tonemap_mode==Environment.TONE_MAPPER_AGX)
	assert(is_equal_approx(air.tonemap_agx_white,12.8))
	demo.queue_free()
	await process_frame
	clear_slot()
	print("PASS: Xinhai weather isolation, renderer ",renderer," quality ",selected," touch ",mobile)
	quit()
