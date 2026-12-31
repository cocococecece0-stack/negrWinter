extends RefCounted
## Half-width, sill, hinge Z and hinge Y in donor metres. Courier has the
## existing twin doors and sliding tray, and needs no donor split.
const PATH:="res://assets/vehicles/luggage_v5/"
const CUT:={
	"pacific":Vector4(.526,.729,1.733,1.066),
	"saloon":Vector4(.544,.794,1.875,1.138),
	"country":Vector4(.586,.783,1.766,1.565),
	"swiftlet":Vector4(.506,.713,1.34,1.484),
	"livery":Vector4(.581,.743,1.824,1.029),
	"porter":Vector4(.617,.8,1.86,1.916),
	"vector":Vector4(.583,.781,1.836,1.58)
}
const Visual=preload("../../morozov_visual_profile.gd")
const Kit=preload("../../architecture_mesh.gd")
var hinge:Node3D
var tray:Node3D
var replaced:Dictionary={}
var amount:=0.
var requested:=false
var mount:=Vector3.ZERO
var key:=""
var bag:MeshInstance3D
var velocity:=Vector2.ZERO
var displacement:=Vector2.ZERO

func reset(car):
	for part in replaced:
		if is_instance_valid(part): part.mesh=replaced[part]
	replaced.clear()
	if is_instance_valid(hinge): hinge.free()
	if is_instance_valid(tray): tray.free()
	key=""
	amount=0.
	requested=false

func _prepare(car)->bool:
	var tier:="mobile" if Visual.mobile() else "pc"
	var path:String=PATH+car.spec.key+"_"+tier+".res"
	if not ResourceLoader.exists(path): return false
	var pieces:MeshLibrary=load(path)
	var data:Vector4=CUT[car.spec.key]
	if pieces.get_meta("cut")!=data: return false
	car.coach.set_far(false)
	key=car.spec.key
	hinge=Node3D.new()
	hinge.name="DeckLid"
	hinge.position=Vector3(0,data.w,data.z)
	car.coach.live.add_child(hinge)
	for component in ["Coach","Trim","Panes","Tail"]:
		var index:=pieces.find_item_by_name(component)
		if index<0: continue
		var part:MeshInstance3D=car.coach.live.get_node(component)
		replaced[part]=part.mesh
		part.mesh=pieces.get_item_mesh(index)
		var moving:=MeshInstance3D.new()
		moving.position=-hinge.position
		moving.mesh=pieces.get_item_mesh(pieces.find_item_by_name(component+"_lid"))
		moving.material_override=part.material_override
		moving.cast_shadow=part.cast_shadow
		hinge.add_child(moving)
	# Recessed returned lip, fluted carpet, side liners, tie-down rails.
	var span:float=clampf(car.spec.extent.z-data.z-.105,.235,.58)
	var y:=data.y-.173
	var x:=data.x
	var z:=data.z+span*.5
	var k:=Kit.new()
	var felt:=Color("322f2d")
	k.box(Vector3(0,y,z),Vector3(x*2.,.036,span),felt,Kit.CLOTH)
	for i in 9:
		k.box(Vector3((i-4)*x*.19,y+.02,z),Vector3(.009,.008,span),Color("494340"),Kit.CLOTH)
	for side in [-1.,1.]:
		k.box(Vector3(x*side,data.y-.047,z),Vector3(.048,.267,span+.08),felt,Kit.CLOTH)
		k.box(Vector3(x*side,data.y+.075,z),Vector3(.058,.023,span+.036),Color("202121"),Kit.METAL)
		k.beam(Vector3(x*.87*side,y+.04,z-.083),Vector3(x*.87*side,y+.04,z+.083),.025,.02,Color("a89b88"),Kit.METAL)
	k.box(Vector3(0,(data.w+y)*.5,data.z),Vector3(x*2.,data.w-y,.04),felt,Kit.CLOTH)
	k.box(Vector3(0,data.y-.094,data.z+span),Vector3(x*2.,.173,.034),felt,Kit.CLOTH)
	tray=Kit.place(car.coach.live,k.bake(),"LuggageWell",12.)
	# This is the existing shipper's case, not a second inventory instance.
	bag=MeshInstance3D.new()
	bag.name="TravelCase"
	bag.mesh=car.coach.fittings(tier).Trunk
	bag.material_override=car.coach.fabric
	bag.scale=Vector3(.55,.53,minf(.57,span*1.84))
	tray.add_child(bag)
	mount=Vector3(-x*.42,y+.025,z)
	bag.position=mount
	return true

func fits(car,person:Vector3)->bool:
	if not CUT.has(car.spec.key): return false
	var d:Vector4=CUT[car.spec.key]
	var reach:=sqrt(pow(d.w-d.y,2)+pow(car.spec.extent.z-d.z,2))
	var rear:=d.z+reach
	var local:Vector3=car.to_local(person)
	if absf(local.x)<d.x+.38 and local.z<rear+.35: return false
	var axes:=Basis(Vector3.UP,car.heading)
	var half:=Vector3(d.x+.04,d.w+.6,reach*.5+.03)
	var at:=Vector3(0,0,d.z+reach*.5)
	if car.handling.road_query.is_valid():
		var q:=PhysicsShapeQueryParameters3D.new()
		q.collision_mask=1
		q.exclude=[car.get_parent().get_rid()]
		q.shape=BoxShape3D.new()
		q.shape.size=Vector3(2.*half.x,half.y-d.y,2.*half.z)
		q.transform=Transform3D(car.global_basis,car.to_global(at+Vector3.UP*(half.y+d.y)*.5))
		return car.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
	return not car.Handling.blocked(car,car.position+axes*at,axes.x,axes.z,half)

func open(car,person:Vector3)->bool:
	if car.occupied or car.swinging or car.coach.extended() or not fits(car,person): return false
	if key!=car.spec.key and not _prepare(car): return false
	requested=true
	car.coach.click()
	return true

func advance(car,dt:float,person:Vector3):
	if key=="": return
	if not is_instance_valid(hinge) or car.spec.key!=key or car.coach.distant or car.occupied:
		reset(car)
		return
	if person.distance_squared_to(car.global_position)>36.: requested=false
	var target:=1. if requested else 0.
	if amount!=target:
		if not fits(car,person): return
		amount=move_toward(amount,target,dt*1.24)
		hinge.rotation.x=-1.26*smoothstep(0.,1.,amount)
		if amount==0.:
			reset(car)
			return
	# Damped travel of the unsecured case is solved even when the lid is shut.
	bag.position=mount+Vector3(displacement.x,0.,displacement.y)

func load_step(dt:float,accel:float,sideways:float,secured:bool):
	if secured:
		velocity=Vector2.ZERO
		displacement=Vector2.ZERO
		return
	velocity+=(Vector2(sideways,accel).limit_length(12.)*.51-displacement*41.-velocity*8.)*dt
	displacement+=velocity*dt
	for i in 2:
		var end:=.067 if i==0 else .014
		if absf(displacement[i])>end:
			displacement[i]=signf(displacement[i])*end
			velocity[i]*=-.12
