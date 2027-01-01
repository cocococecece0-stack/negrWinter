extends "res://tools/wave7/connected/closet.gd"
func run():
	var resume:bool="--resume" in flags
	await boot(resume)
	var car=scene.car
	var id:int=car.get_instance_id()
	if resume:
		var saved:Dictionary=Ap.read(w).vehicles
		assert(saved.size()==8)
		assert(car.spec.key=="country")
		assert(car.coach.get_meta("appearance")==saved.country)
		assert(car.coach.body_finish.get_shader_parameter("custom_enamel")==Color("863340"))
		assert(car.registry.rows.size()==8)
		print("REOPEN active=",car.spec.key," finishes=",saved.size())
	else:
		var original:Vector3=scene.hero.position
		scene.hero.position=car.position+Vector3.RIGHT*10.
		hub.open("garage")
		await frames(3)
		assert(not hub.surface.leased and not hub.surface.can_select() and not hub.surface.can_drive())
		hub.close()
		scene.hero.position=car.to_global(Vector3(0,0,4.5))
		await frames(3)
		hub.open("garage")
		await frames(3)
		var page=hub.surface
		layout()
		assert(page.leased)
		var before:Dictionary=car.registry.record().duplicate(true)
		await tap("car/2")
		assert(page.stand and page.stand.find_child("Coach",true,false).mesh)
		assert(not car.coach.visible and car.registry.record()==before)
		await tap("inside")
		assert(page.camera.global_position.distance_to(car.to_global(page.chosen().eye))<.002)
		await tap("inside")
		await tap("car/0")
		await tap("tune/paint/pearl")
		assert(page.dirty())
		await tap("revert")
		assert(not page.dirty() and car.coach.get_meta("appearance").paint=="factory")
		for index in [0,2,5,1,7,4,6,3]:
			if not page.items.has("car/"+str(index)):await tap("next" if page.first<index else "prev")
			await tap("car/"+str(index))
			var key:String=page.chosen().key
			if not page.is_current():
				assert(page.stand and page.can_select())
				await tap("select")
			assert(car.spec.key==key and page.is_current() and car.get_instance_id()==id)
			assert(car.wheels.size()==4 and car.leaves.size()==2 and car.get_children().filter(func(n):return n.get_script()==car.Coach).size()==1)
			await tap("tab/paint")
			await tap("tune/paint/claret" if index%2 else "tune/paint/pine")
			await tap("tune/coat/metal")
			await tap("tab/wheels")
			await tap("tune/hub/bronze")
			await tap("tab/cabin")
			await tap("tune/trim/night")
			layout()
			await tap("save")
			assert(not page.dirty())
			var saved:Dictionary=Ap.read(w).vehicles[key]
			assert(saved.coat=="metal" and saved.hub=="bronze" and saved.trim=="night")
			car.registry.finish(car)
			car.coach.set_far(true)
			car.coach.set_far(false)
			assert(car.coach.get_meta("appearance")==saved and car.coach.body_finish.get_shader_parameter("finish_type")==2)
			for wheel in car.wheels:
				var metal:StandardMaterial3D=wheel.get_child(0).get_child(0).material_override
				assert(metal.albedo_color.is_equal_approx(Color("b39773")) and metal!=car.metal)
			print("FLEET model=",key," applied=",saved," stable=",id)
		await tap("back")
		await frames(4)
		assert(not motion.borrowed and car.coach.is_visible_in_tree())
		scene.hero.position=original
		assert(scene.save_game())
	unload_current_scene()
	await frames(10)
	print("FLEET_PASS resume=",resume)
	quit()
