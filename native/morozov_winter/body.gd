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

func oval(pos: Vector3, size: Vector3, m: Material, parent: Node3D, _segments:=24, _rings:=14) -> MeshInstance3D:
	# Spend the small mirror's tessellation on its actual stalk and insert.
	return super.oval(pos,size,m,parent,8,4)

func assemble(vehicle: Node3D, wheel: Mesh):
	build_parked(vehicle,null,wheel)
	for child in vehicle.get_children():
		if child is MeshInstance3D and child.mesh==wheel:
			child.position.x = TRACK*signf(child.position.x)
	for side in [-1.,1.]:
		var arm := box(Vector3(side*.852,1.026,-.678),Vector3(.31,.049,.073),trim,vehicle)
		arm.rotation.z = side*.34
		box(Vector3(side*.99,1.08,-.607),Vector3(.164,.077,.017),car.metal,vehicle)
		# A formed rocker under the door, with a vertical return.
		box(Vector3(side*.917,.308,-.038),Vector3(.089,.073,1.46),trim,vehicle)
		for axle in WHEEL_Z:
			var arch_lip := func(u: float, v: float):
				var a := lerpf(-.18,PI+.18,u)
				var r := .462+v*.062
				var z: float = axle+cos(a)*r
				var x := section(STATIONS,z).y+.019-v*.032
				return Vector3(side*x,.442+sin(a)*r,z)
			surface(arch_lip,12,1,car.paint,vehicle,side>0.)
	# Fascia bridge and bumper rub strips, in the existing trim batch.
	box(Vector3(0,.778,2.143),Vector3(.88,.081,.034),trim,vehicle)
	box(Vector3(0,.475,2.15),Vector3(1.39,.073,.065),trim,vehicle)
	box(Vector3(0,.476,-2.198),Vector3(1.32,.054,.071),trim,vehicle)
