extends StaticBody3D
## Reversible local components of a route marker. One body, one surface per
## state, no physics outside the resident ring. A damaged sign keeps its sill.
const Kit=preload("../../architecture_mesh.gd")
const METAL=Color("534e45")
const LIGHT=Color("e5cd9f")
const PAINT={"MOROZOV":"885535","AURELIA":"326463","XINHAI":"944235","NOCTIS":"987647","CORRIDORS":"bc6c39","ATLAS":"9c7e48"}
var id:=""
var stage:=-1
var repair:=false
var visual:MeshInstance3D
var panels:=[]
var city_entry:=[]
var host_city

static func build(region:String,n:int,fitting:bool)->Mesh:
	var k:=Kit.new()
	var color:=Color(PAINT[region])
	var old:=region in ["NOCTIS","ATLAS"]
	var wood:=Kit.ASH if old else Kit.METAL
	for side in [-1.,1.]:
		var x:float=.71*side
		k.box(Vector3(x,.085,0),Vector3(.26,.19,.48),Color("857d6f"),Kit.STONE)
		k.taper(Vector3(x,.17,0),1.2,.061,.045,METAL,wood,8)
		k.taper(Vector3(x,1.37,0),.12,.086,.02,color,Kit.METAL,8)
		k.box(Vector3(x,.31,0),Vector3(.16,.08,.17),color,Kit.METAL)
	k.box(Vector3(0,.31,0),Vector3(1.43,.092,.11),METAL,wood)
	for i in 3:
		var x:float=(i-1)*.425
		if i<n:
			var b:=Basis(Vector3.RIGHT,(1.43 if i%2 else -1.43))
			k.box(Vector3(x,.118,.04),Vector3(.383,.62,.06),color.darkened(.39),wood,b)
			continue
		k.box(Vector3(x,.912,0),Vector3(.409,.78,.08),color,wood)
		for side in [-1.,1.]:
			var z:float=side*.047
			k.beam(Vector3(x-.135,.817,z),Vector3(x,1.033,z),.049,.018,LIGHT,Kit.PAINT)
			k.beam(Vector3(x+.135,.817,z),Vector3(x,1.033,z),.049,.018,LIGHT,Kit.PAINT)
			for h in [.58,1.246]:
				k.box(Vector3(x,h,z),Vector3(.309,.024,.015),METAL,Kit.METAL)
	if old:
		k.beam(Vector3(-.71,1.37,0),Vector3(0,1.73,0),.08,.1,METAL)
		k.beam(Vector3(.71,1.37,0),Vector3(0,1.73,0),.08,.1,METAL)
	else:
		k.box(Vector3(0,1.355,0),Vector3(1.64,.062,.22),METAL,Kit.METAL)
		if region=="MOROZOV": k.box(Vector3(0,1.405,0),Vector3(1.58,.043,.21),Color("c6ced3"),Kit.SNOW)
	if fitting:
		for side in [-1.,1.]:
			var z:float=side*.17
			k.beam(Vector3(-.67,.36,z),Vector3(.67,1.29,z),.115,.04,Color("a86c34"),Kit.ASH)
			for i in 4: k.box(Vector3(-.48+.32*i,1.33,z),Vector3(.115,.082,.06),LIGHT,Kit.LIGHT)
	return k.bake()

func _shape(p:Vector3,s:Vector3):
	var node:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=s
	node.shape=box
	add_child(node)
	node.position=p
	return node

func setup(row:Dictionary,city):
	id=row.id
	set_meta("causal_zone",id)
	host_city=city
	collision_layer=1
	collision_mask=0
	rotation.y=-atan2(row.along.z,row.along.x)
	visual=MeshInstance3D.new()
	visual.name="Marker"
	add_child(visual)
	_shape(Vector3(0,.16,0),Vector3(1.63,.36,.41))
	for side in [-1.,1.]: _shape(Vector3(.71*side,.85,0),Vector3(.13,1.1,.15))
	for i in 3: panels.append(_shape(Vector3((i-1)*.425,.91,0),Vector3(.409,.78,.09)))
	if city:
		city_entry=[AABB(position-Vector3(.22,0,.82),Vector3(.44,1.4,1.64)),self]
		city.solids.append(city_entry)

func sync(region:String,n:int,fitting:bool,cache:Dictionary,eye:Vector3):
	if stage==n and repair==fitting: return
	# Hold the current mesh AND collision while the player occupies the aperture.
	if stage>n and Vector2(eye.x-position.x,eye.z-position.z).length()<1.23: return
	stage=n
	repair=fitting
	var key:="%s.%d.%d"%[region,n,int(repair)]
	if not cache.has(key): cache[key]=build(region,n,repair)
	visual.mesh=cache[key]
	for i in panels.size(): panels[i].disabled=i<n

func _exit_tree():
	if is_instance_valid(host_city): host_city.solids.erase(city_entry)
