extends RefCounted
## Chassis coordinates in metres, door hinge at the A pillar. Positive Z is aft.
const GT=preload("coach.gd").GT
const Root="res://assets/transport/road/"
const Fleet=[GT,{
	"key":"saloon","name":"Meridian S","root":Root+"saloon/",
	"lock":0.97,"travel":0.081,"spring":0.91,"grip":1.0,"brake":0.98,"coast":3.8,
	"track":.7974,"front":-1.472,"rear":1.385,"radius":.3558,
	"hinge":Vector3(.855,.69,-.922),"width":1.11,
	"column":Vector3(-.373,.913,-.558),"eye":Vector3(-.373,1.196,-.09),
	"blade":Vector3(.327,.996,-1.25),"slope":.96,
	"nose":Vector3(.647,.675,-2.342),"seat":Vector3(-.373,.251,-.09),
	"extent":Vector3(1.13,1.53,2.46),"mass":1770.,"drive":.72,"power":.82
},{
	"key":"courier","name":"Courier 30","root":Root+"courier/",
	"lock":0.98,"travel":0.095,"spring":0.81,"grip":0.96,"brake":1.0,"coast":3.8,
	"track":.839,"front":-1.9321,"rear":1.724,"radius":.3646,
	"hinge":Vector3(.928,1.03,-1.665),"width":1.076,
	"column":Vector3(-.531,1.409,-1.364),"eye":Vector3(-.531,1.735,-.878),
	"blade":Vector3(.393,1.409,-2.049),"slope":.77,
	"nose":Vector3(.72,.878,-2.768),"seat":Vector3(-.531,.785,-.878),
	"extent":Vector3(1.17,2.59,2.98),"mass":2790.,"drive":.08,"power":.63
},{
	"key":"country","name":"Summit X","root":Root+"country/",
	"lock":1.0,"travel":0.109,"spring":0.98,"grip":1.0,"brake":1.0,"coast":3.8,
	"track":.898,"front":-1.37,"rear":1.64,"radius":.3642,
	"hinge":Vector3(.935,.764,-.714),"width":1.49,
	"column":Vector3(-.407,1.012,-.327),"eye":Vector3(-.407,1.319,.127),
	"blade":Vector3(.325,1.142,-.927),"slope":.88,
	"nose":Vector3(.801,.892,-2.071),"seat":Vector3(-.407,.367,.127),
	"extent":Vector3(1.11,1.79,2.32),"mass":1655.,"drive":.54,"power":.87
},{
	"key":"swiftlet","name":"Swiftlet 16","root":Root+"v3/swiftlet/","atlas":Root+"street/",
	"lock":1.06,"travel":0.071,"spring":1.12,"grip":0.973,"brake":0.95,"coast":3.45,
	"track":.6993,"front":-1.1732,"rear":1.317,"radius":.3283,
	"hinge":Vector3(.776,.7,-.7),"width":1.034,
	"column":Vector3(-.3665,1.0152,-.5678),"eye":Vector3(-.3665,1.268,-.096),
	"blade":Vector3(.22,1.089,-.821),"slope":1.14,
	"nose":Vector3(.561,.84,-1.65),"seat":Vector3(-.3665,.327,-.096),
	"extent":Vector3(.951,1.54,1.854),"mass":1030.,"drive":1.,"power":.74
},{
	"key":"livery","name":"Lantern L8","root":Root+"v3/livery/","atlas":Root+"street/",
	"lock":0.94,"travel":0.101,"spring":0.75,"grip":0.974,"brake":0.955,"coast":3.15,
	"track":.7849,"front":-1.7736,"rear":1.143,"radius":.349,
	"hinge":Vector3(.86,.704,-1.14),"width":1.225,
	"column":Vector3(-.3816,.9152,-.7684),"eye":Vector3(-.3816,1.181,-.294),
	"blade":Vector3(.31,1.014,-1.338),"slope":.993,
	"nose":Vector3(.571,.69,-2.68),"seat":Vector3(-.3816,.24,-.294),
	"extent":Vector3(1.,1.61,2.885),"mass":1940.,"drive":0.,"power":.83
},{
	"key":"porter","name":"Porter 8","root":Root+"v3/porter/","trim_atlas":true,
	"lock":1.02,"travel":0.111,"spring":0.69,"grip":0.926,"brake":0.88,"coast":3.65,
	"track":.7592,"front":-1.1698,"rear":1.274,"radius":.3525,
	"hinge":Vector3(.85,1.21,-1.805),"width":.994,
	"column":Vector3(-.4517,1.3416,-1.417),"eye":Vector3(-.4517,1.596,-.975),
	"blade":Vector3(.33,1.409,-1.969),"slope":.57,
	"nose":Vector3(.605,.876,-2.24),"seat":Vector3(-.4517,.662,-.975),
	"extent":Vector3(1.065,2.08,2.272),"mass":1650.,"drive":.04,"power":.68
},{
	"key":"vector","name":"Vector E6","root":Root+"v3/vector/","atlas":Root+"street/",
	"lock":0.953,"travel":0.088,"spring":1.19,"grip":1.035,"brake":1.055,"coast":5.8,
	"track":.796,"front":-1.5145,"rear":1.386,"radius":.3834,
	"hinge":Vector3(.905,.8,-.956),"width":1.138,
	"column":Vector3(-.3954,1.0177,-.984),"eye":Vector3(-.3954,1.325,-.474),
	"blade":Vector3(.27,1.205,-1.085),"slope":1.18,
	"nose":Vector3(.706,.833,-2.263),"seat":Vector3(-.3954,.384,-.474),
	"extent":Vector3(1.054,1.69,2.463),"mass":2370.,"drive":.48,"power":1.14
}]
const Paint=["547479","34425b","c5c1ae","7c3832","4b8b83","dfa636","315785","613548"]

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
