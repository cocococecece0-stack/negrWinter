extends RefCounted
## Chassis coordinates in metres, door hinge at the A pillar. Positive Z is aft.
const GT=preload("coach.gd").GT
const Root="res://assets/transport/road/"
const Fleet=[GT,{
	"key":"saloon","name":"Meridian S","root":Root+"saloon/",
	"track":.7974,"front":-1.472,"rear":1.385,"radius":.3558,
	"hinge":Vector3(.855,.69,-.922),"width":1.11,
	"column":Vector3(-.373,.913,-.558),"eye":Vector3(-.373,1.196,-.09),
	"blade":Vector3(.327,.965,-1.169),"slope":.76,
	"nose":Vector3(.647,.675,-2.342),"seat":Vector3(-.373,.251,-.09),
	"extent":Vector3(1.13,1.53,2.46),"mass":1770.,"drive":.72,"power":.82
},{
	"key":"courier","name":"Courier 30","root":Root+"courier/",
	"track":.839,"front":-1.9321,"rear":1.724,"radius":.3646,
	"hinge":Vector3(.928,1.03,-1.665),"width":1.076,
	"column":Vector3(-.531,1.409,-1.364),"eye":Vector3(-.531,1.735,-.878),
	"blade":Vector3(.393,1.385,-2.023),"slope":1.,
	"nose":Vector3(.72,.878,-2.768),"seat":Vector3(-.531,.785,-.878),
	"extent":Vector3(1.17,2.59,2.98),"mass":2790.,"drive":.08,"power":.63
},{
	"key":"country","name":"Summit X","root":Root+"country/",
	"track":.898,"front":-1.37,"rear":1.64,"radius":.3642,
	"hinge":Vector3(.935,.764,-.714),"width":1.49,
	"column":Vector3(-.407,1.012,-.327),"eye":Vector3(-.407,1.319,.127),
	"blade":Vector3(.325,1.137,-.922),"slope":.95,
	"nose":Vector3(.801,.892,-2.071),"seat":Vector3(-.407,.367,.127),
	"extent":Vector3(1.11,1.79,2.32),"mass":1655.,"drive":.54,"power":.87
}]
const Paint=["547479","34425b","c5c1ae","7c3832"]

static func lookup(key: Variant) -> int:
	for i in Fleet.size():
		if key==Fleet[i].key: return i
	return 0

static func mount(car, index: int):
	if car.spec.key==Fleet[index].key: return
	car.coach.free()
	for list in [car.head,car.wheels,car.pedals,car.blades,car.leaves]: list.clear()
	car.column=Node3D.new()
	car.gauge=Node3D.new()
	car.wheel_roll=0.
	car.spec=Fleet[index]
	car.paint.albedo_color=Color(Paint[index])
	car.coach=preload("coach.gd").new()
	car.add_child(car.coach)
	car.coach.build(car,car.spec)
	if car.handling.suspension.patch:
		car.handling.suspension.patch.mesh.size=Vector2(2.83,car.spec.extent.z*2.+.98)
	car.park()

static func try_model(car,index: int,p: Vector3,yaw: float) -> bool:
	var frame:=Basis(Vector3.UP,yaw)
	if car.Handling.blocked(car,p,frame.x,frame.z,Fleet[index].extent): return false
	mount(car,index)
	return true
