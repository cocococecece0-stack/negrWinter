extends "res://tools/interior_world/routes.gd"
## Stream the playable grid in strips. Count actual podiums, not theoretical lots.
func _run():
	demo = Demo.instantiate()
	demo.save_slot = QA_SLOT
	demo.sandbox_run = true
	root.add_child(demo)
	p = demo.player
	city = demo.districts
	stream = p.interior_world
	touch = demo.get_node("TouchControls")
	touch.set_enabled(true)
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	city.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send"},true)
	check(city.travel(8),"aurelia")
	var sites := {}
	var by_region := [0,0,0,0]
	var edge := 0
	# Each stream covers 5 x 5 cells. The player's established travel bounds
	# include the inner halves of perimeter cells.
	for x in [72,77,82,87,90]:
		for z in [-8,-3,2,7,10]:
			city.stream(Vector3(x*100.,1,z*100.))
			for key in city.tiles:
				if key.x<70 or key.x>90 or abs(key.y)>10: continue
				var gallery = city.tiles[key].get_node_or_null("Gallery")
				if not gallery: continue
				var o: Vector3 = gallery.global_position
				sites[gallery.save_key] = [o,-gallery.title.position.z-.32]
			await process_frame
	print("GENERATED ",sites.size())
	for id in sites:
		var o: Vector3 = sites[id][0]
		var z: float = sites[id][1]
		if o.x<7001 or o.x>8999 or o.z+z-2.<-999 or o.z+z+2.62>999:
			edge += 1
			continue
		var side := 1. if id.hash()%2 else -1.
		await visit_path("aurelia/"+id,[o+Vector3(0,0,z-2),o+Vector3(0,0,z+2.62),o+Vector3(side*4.65,0,z+2.62)])
		by_region[Chapter.zone(Vector3(roundf(o.x/100.)*100.,0,roundf(o.z/100.)*100.)-Chapter.HUB)] += 1
		if issues.size()>10: break
	check(visited.size()+edge==sites.size() and visited.size()>100,"grid")
	check(visited.size()==137 and trades.size()==4,"live tenants")
	print("TENANTS ",trades)
	print("GALLERY_SWEEP rooms=",visited.size()," regions=",by_region," outside=",edge," inputs=",actions," seats=",seats," checks=",checks," fails=",issues.size())
	demo.free()
	quit(0 if issues.is_empty() else 1)
