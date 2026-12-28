extends Node3D
## One architectural exhibition per streamed podium. Only the nearby exhibit
## owns a live lamp. The scale model cycles through the city's four districts.
const TITLES := ["Биржа","Медный квартал","Сады Эстакады","Стеклянный мыс"]
const PALETTE := [Color("89c8e7"),Color("ed995a"),Color("82d49a"),Color("acb5ff")]
const PROFILES := [
	[3,5,4,6,10,7,2,4,5], [4,5,4,5,2,5,4,5,4],
	[2,6,2,1,2,1,2,6,2], [8,3,6,5,8,3,3,6,9]]
var exhibit := 0
var save_key: String
var lamp := OmniLight3D.new()
var title := Label3D.new()
var model := MultiMeshInstance3D.new()
var tint := StandardMaterial3D.new()

func setup(manager, area: int, width: float, depth: float):
	name = "Gallery"
	save_key = "aurelia_exhibit_%d_%d" % [get_parent().position.x,get_parent().position.z]
	var value = manager.scene.world.progress.get(save_key,area)
	exhibit = clampi(int(value),0,3) if value is float or value is int else area
	var brass := Color("c99258")
	var slate := Color("253844")
	var trim := []
	# Recessed wall bays and a continuous cornice around the illuminated model.
	for side in [-1,1]:
		var x: float = side*(width*.5-.22)
		for j in 9:
			var z := (j-4)*depth*.1
			trim.append([Vector3(x,2.42,z),Vector3(.12,4.7,.09),brass,3])
		for y in [1.5,3.9,4.68]:
			trim.append([Vector3(x,y,0),Vector3(.15,.09,depth-.3),brass,3])
		for j in 5:
			trim.append([Vector3(side*(2.8+j*.94),2.55,depth*.5-.2),Vector3(.76,3.6,.1),slate,3])
		trim.append([Vector3(side*1.68,2.42,depth*.5-.24),Vector3(.12,4.75,.2),brass,3])
	var plinth := Vector3(0,.41,2.4)
	var size := Vector3(2.56,1.,2.56)
	manager._solid(get_parent(),position+plinth,size)
	trim.append([plinth,size,slate,3])
	trim.append([Vector3(0,.93,2.4),Vector3(2.62,.06,2.62),brass,3])
	trim.append([Vector3(0,4.6,2.4),Vector3(3.4,.16,3.4),slate,3])
	for x in [-1.4,1.4]:
		trim.append([Vector3(x,4.72,2.4),Vector3(.08,.38,.08),brass,3])
	manager.chapter.fittings.gallery(self,width,manager.chapter.art.indoor)
	manager._batch(self,trim,manager.basic)
	get_child(-1).material_override = manager.chapter.art.panels
	get_child(-1).visibility_range_end = 54.
	model.multimesh = MultiMesh.new()
	model.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	model.multimesh.mesh = manager.cube
	model.multimesh.instance_count = 27
	tint.metallic = .42
	tint.roughness = .24
	tint.emission_enabled = true
	tint.emission_energy_multiplier = .45
	model.material_override = tint
	model.visibility_range_end = 52
	add_child(model)
	title.position = Vector3(0,3.28,depth*.5-.32)
	title.rotation.y = PI
	title.pixel_size = .009
	title.font_size = 48
	title.visibility_range_end = 38
	add_child(title)
	lamp.position = Vector3(0,3.94,2.4)
	lamp.omni_range = 8
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 18
	lamp.distance_fade_length = 10
	lamp.light_energy = 3.4
	lamp.shadow_enabled = false
	add_child(lamp)
	_refresh()

func in_reach(player: Vector3) -> bool:
	return to_local(player).distance_to(Vector3(0,1,2.4)) < 3.1

func cycle(world):
	exhibit = (exhibit+1)%4
	world.progress[save_key] = exhibit
	world.save_world()
	_refresh()

func _refresh():
	var color: Color = PALETTE[exhibit]
	title.text = "%02d / %s" % [exhibit+1,TITLES[exhibit]]
	title.modulate = color
	lamp.light_color = color.lightened(.32)
	tint.albedo_color = color
	tint.emission = color
	for i in 9:
		var height: float = .14*PROFILES[exhibit][i]
		var foot := Vector3((i%3-1)*.78,.96,2.4+(floori(i/3.)-1)*.78)
		for j in 3:
			var width := .54-j*.105
			var size := Vector3(width,height/3.,width)
			model.multimesh.set_instance_transform(i*3+j,Transform3D(Basis.from_scale(size),foot+Vector3.UP*size.y*(j+.5)))
