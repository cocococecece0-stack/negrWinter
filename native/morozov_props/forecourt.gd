extends RefCounted
## One local box in the current district hub. Update once on entry or weather
## changes. No capture when the hub is streamed only as a background neighbour.
const Profile = preload("res://native/morozov_visual_profile.gd")
var probe: ReflectionProbe
var preset := -1
var owner_id := 0

func sync(parent: Node3D, mode: int):
	var city = parent.get_parent()
	var tile: Node3D = city.tiles.get(city.center)
	var hub: bool = tile!=null and tile.has_node("WaitingRoom") and city.region(tile.position)<8
	# Allocating one native probe reserves the entire scenario atlas.
	# Keep the existing two-row panorama and use box projection on mobile.
	if hub:
		hub = not Profile.mobile() and RenderingServer.get_current_rendering_method()=="forward_plus" and Profile.selected()==Profile.Quality.ULTRA
	if hub and probe and owner_id==tile.get_instance_id() and preset==mode: return
	if probe:
		probe.hide()
		probe.queue_free()
		probe = null
	if not hub: return
	preset = mode
	owner_id = tile.get_instance_id()
	var station: Vector3 = tile.get_node("WaitingRoom").position
	probe = ReflectionProbe.new()
	probe.name = "Forecourt"
	probe.size = Vector3(33.,10.,34.)
	probe.max_distance = 39.
	probe.box_projection = true
	probe.enable_shadows = false
	probe.intensity = [.39,.54,.27][mode]
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.position = tile.position+Vector3(station.x*.325,2.45,station.z-3.)
	parent.add_child(probe)

# Ground receiver reads actual vehicle locations. Neither parking decisions
# nor district boundaries are duplicated in the paving material.
static func contact(city):
	var tile: Node3D = city.tiles.get(city.center)
	var anchors := Vector4(1e5,1e5,1e5,1e5)
	if tile:
		var bus: Node3D = tile.get_node_or_null("CrewCoach")
		var car: Node3D = tile.get_node_or_null("UtilityEstate")
		if bus:
			anchors.x = bus.global_position.x
			anchors.y = bus.global_position.z
		if car:
			anchors.z = car.global_position.x
			anchors.w = car.global_position.z
	city.basic.set_shader_parameter("parked_xz",anchors)
