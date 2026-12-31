extends "res://tools/animation_v2/entry.gd"
const Catalog=preload("res://native/transport/garage/catalog.gd")
func run():
	assert(args.has("--disposable") and not FileAccess.file_exists("user://tide.cfg"))
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await ticks(8)
	var g=current_scene
	g.ui.toggle("")
	var car=g.car
	var k=g.kit
	var seen:={}
	for i in Catalog.Fleet.size():
		var key:String=Catalog.Fleet[i].key
		Catalog.mount(car,i)
		var stock:Mesh=car.coach.live.get_node("Coach").mesh
		if key=="courier":
			g.hero.position=car.to_global(Vector3(1.65,0,3.58))
			assert(car.cycle(g.hero.position))
			await ticks(hz*2)
			assert(car.coach.travel==car.coach.STROKE and car.coach.gates[1].rotation.y>1.5)
			g.hero.position=car.to_global(Vector3(-1.65,0,3.58))
			assert(car.cycle(g.hero.position) and car.strapped and car.coach.belts.visible)
			g.hero.position=car.to_global(Vector3(1.65,0,3.58))
			assert(car.cycle(g.hero.position))
			await ticks(hz*2)
			assert(not car.coach.extended())
		else:
			for tier in ["mobile","pc"]:
				var lib:MeshLibrary=load(car.hold.PATH+key+"_"+tier+".res")
				assert(lib.get_meta("cut")==car.hold.CUT[key])
				assert(lib.get_meta("source_sha256")==FileAccess.get_sha256("res://assets/vehicles/hero_v4/"+key+"/"+tier+".glb"))
			g.hero.position=car.to_global(Vector3(0,0,4.55))
			g.vel=Vector3.ZERO
			assert(not car.hold.fits(car,car.to_global(Vector3(0,0,car.spec.extent.z))))
			g.command(KEY_5)
			await ticks(hz)
			assert(k.locker and k.gear.visible and car.hold.amount==1.,key)
			assert(car.hold.hinge.rotation.x< -1.2 and car.hold.bag.is_visible_in_tree())
			assert(car.coach.live.get_node("Coach").mesh!=stock)
			assert(not car.access(1,g.hero,true))
			if key=="pacific":
				g.cool=0.
				g.ui.touch.press(KEY_F)
				assert(k.available())
			elif key=="saloon":
				g.cool=0.
				g.ui.touch.press(KEY_F)
				assert(not k.available())
			else: g.command(KEY_1)
			await ticks(hz)
			assert(not car.hold.key and not car.coach.live.has_node("DeckLid"))
			assert(car.coach.live.get_node("Coach").mesh==stock)
		assert(not seen.has(car.registry.active))
		seen[car.registry.active]=true
		print("CARGO ",key," slots=",k.port.projection("item",k.CATCHER).get("value",0))
	var data:Dictionary=car.checkpoint()
	assert(data[car.registry.FIELD].rows.size()==8)
	car.restore(data)
	assert(car.registry.active=="garage.vector" and not k.available())
	assert(seen.size()==8)
	g.queue_free()
	await ticks(7)
	print("LOCKER_PASS chassis=",seen.size()," active=",hz)
	quit()
