extends "res://tools/urban_final/frontages.gd"
## Exercise actual frustum tests and the stateful near/far switch on both
## sides of its guard band. Only the sampling camera moves during the sweep.
const Hardware = preload("res://native/architecture_identity/batches.gd")
var checked_parts := {}
var courts := {}

func _view(view):
	await super._view(view)
	var kit = get_nodes_in_group("architecture_orders").front()
	var cam: Camera3D = demo.player.camera
	var saved := cam.global_transform
	var scale_lod := (1.6 if kit.pc else 1.)*clampf(.7/tan(deg_to_rad(cam.fov*.5)),.8,2.)
	for id in kit.owners:
		var piers := {}
		for rec in kit.owners[id]:
			var key: String = rec[0]
			if not Hardware.HARDWARE.has(key): continue
			if kit.library=="noctis": piers[rec[1].origin] = true
			if checked_parts.has(key): continue
			var target: Vector3 = kit.global_transform*rec[2]
			var out: Vector3 = (kit.global_basis*rec[1].basis.z).normalized()
			var edge: float = scale_lod*rec[6]
			var end: float = rec[4]*(1.45 if kit.pc else 1.)
			var sequence := [[4.,key],[edge*1.08,key],[edge*1.21,key+"Far"],
					[edge*1.06,key+"Far"],[end+2.,""],[end-2.,key+"Far"],[edge*.91,key]]
			for step in sequence:
				cam.global_position = target+out*(step[0]+rec[3])
				cam.look_at(target)
				kit._process(0.)
				assert(rec[5]==step[1],str(key,step,rec[5]))
				if step[1]!="": assert(kit.batches[step[1]].visible_instance_count>0)
			checked_parts[key] = snappedf(edge,.1)
		if kit.library=="noctis":
			assert(piers.size()==8)
			courts[id] = true
	cam.global_transform = saved
	kit._process(0.)

func itinerary():
	var list: Array = super.itinerary()
	# The exchange itinerary alone never streams the garden podiums.
	for v in Views.POINTS:
		if v[0]=="garden-boulevard": list.append(v)
	return list

func _run():
	await super._run()
	assert(checked_parts.size()==Hardware.HARDWARE.size() and courts.size()==3,str(checked_parts,courts))
	print("DETAIL_PASS ",checked_parts)
