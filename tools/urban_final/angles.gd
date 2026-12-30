extends "res://tools/urban_final/frontages.gd"
## Second angles and skyline checks for the 8 pedestrian runs. In headless
## mode this checks residency and transforms, not the colour of pixels.
func itinerary():
	return [
		["north-drive",0,Vector3(127,1.65,-93.6),Vector3(131,.25,-89),2],
		["north-over",0,Vector3(166,33,-156),Vector3(129,9,-71),0],
		["mill-return",2,Vector3(42.5,1.65,111),Vector3(29,4,119),0],
		["mill-over",2,Vector3(-76,25,36),Vector3(33,12,128),1],
		["exchange-return",8,Vector3(87,1.68,12),Vector3(73,3.3,19),0],
		["exchange-over",8,Vector3(48,126,-148),Vector3(117,36,27),0],
		["station-return",8,Vector3(-10,1.65,26),Vector3(-5,8,27),2],
		["station-over",8,Vector3(0,50.5,-94),Vector3(-29,23,34),0],
		["stalls",9,Vector3(-23,1.66,-17),Vector3(-26,2.77,-25),1],
		["lock-over",9,Vector3(49,33,82),Vector3(-26,8,-31),0],
		["wharf-return",9,Vector3(-101,1.67,304),Vector3(-126,5,316),0],
		["wharf-over",9,Vector3(-43,51,222),Vector3(-126,14,326),3],
		["lower-pier",10,Vector3(9,1.65,33),Vector3(15,2.5,38),0],
		["nave-over",10,Vector3(0,29,93),Vector3(0,8,32),0],
		["register",10,Vector3(150,33.65,-17),Vector3(150,38,-28),1],
		["bridge-over",10,Vector3(109,58,-35),Vector3(150,35,6),1],
	]

func _view(view):
	await super._view(view)
	var cam: Camera3D = demo.player.camera
	var kit = get_nodes_in_group("architecture_orders").front()
	var start := cam.global_transform
	for i in 4:
		cam.global_basis = Basis(Vector3.UP,i*PI*.5)*start.basis
		kit._process(0.)
		for batch: MultiMesh in kit.batches.values():
			assert(batch.visible_instance_count>=0 and batch.visible_instance_count<=batch.instance_count)
	cam.global_transform = start
	kit._process(0.)
	if view[0]=="register":
		var train = city.night_city.find_child("ArchiveRegister",true,false)
		assert(train and train.is_visible_in_tree() and train.wheels.size()==2)
		var centre: Vector3 = train.global_position-city.night_city.HUB
		assert(centre.distance_to(Vector3(150,39.08,-27.41))<.02,str(centre))
		assert(cam.is_position_in_frustum(train.global_position))
		var before: float = train.wheels[0].rotation.z
		await process_frame
		await process_frame
		var a: float = train.wheels[0].rotation.z
		var b: float = train.wheels[1].rotation.z
		assert(not is_equal_approx(before,a) and absf(wrapf(2.*a+b-PI/12.,-PI,PI))<.001)
		print("REGISTER_PASS ",centre," pitch ",a," ",b)
