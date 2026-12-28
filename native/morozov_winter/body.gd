extends "res://native/coupe_model.gd"
## Stationary winter coupe only. Keep the moving vehicle, wheelbase,
## ground clearance and collision hull unchanged.
const TRACK := .83

func body_point(u: float, v: float) -> Vector3:
	var p := super.body_point(u,v)
	# Raise the stamped shoulder over the tyre crown. Leave the bonnet,
	# boot and lower return on the original section.
	var dz := minf(absf(p.z-WHEEL_Z[0]),absf(p.z-WHEEL_Z[1]))
	var shoulder := (1.-smoothstep(.19,.74,dz))*smoothstep(.54,.94,absf(p.x))
	p.y += .112*shoulder*smoothstep(.61,.83,p.y)
	return p

# The collider and the shadow hull retain the original dimensions. Only
# parked cars use the new shell, leaving the drivable coupe independent.
func assemble(vehicle: Node3D, wheel: Mesh, far := false):
	var tier := "mobile" if preload("res://native/morozov_visual_profile.gd").mobile() else "pc"
	if far: tier = "mobile_far"
	var source: Node = load("res://assets/morozov_v3/fastback_"+tier+".glb").instantiate()
	var seal := StandardMaterial3D.new()
	vehicle.material(seal,Color("181c21"),.67,.08)
	var fitting := ShaderMaterial.new()
	fitting.shader = preload("res://native/morozov_winter/fittings.gdshader")
	fitting.set_shader_parameter("spots",preload("res://native/north/street.gd")._plate("res://assets/north/water_spots.jpg"))
	fitting.set_shader_parameter("marks",preload("res://assets/morozov_v3/registration.png"))
	var materials := {"Body":vehicle.paint,"Glass":vehicle.glass,"Seal":seal,"Plate":fitting,
		"Optic":fitting,"Tail":fitting,"Satin":fitting}
	# Use the same order for both LODs even if an exporter sorts by name.
	for key in materials:
		var piece := source.find_child(key,true,false) as MeshInstance3D
		vehicle.mesh_piece(piece.mesh,materials[key],Vector3.ZERO)
	source.free()
	for side in [-1.,1.]:
		for axle in WHEEL_Z:
			var tyre: MeshInstance3D = vehicle.mesh_piece(wheel,vehicle.rubber,Vector3(side*TRACK,.42,axle))
			if side<0.: tyre.rotation.y = PI
