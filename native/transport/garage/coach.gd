extends Node3D
## Metres, +Y up, -Z forward. All shell meshes share the chassis origin except
## the column and rims. The suspension retains PR99's virtual contact datums.
const Root="res://assets/transport/pacific/"
const Motion=preload("res://native/transport/carriage.gd")
const Visual=preload("res://native/morozov_visual_profile.gd")
const GT={
	"key":"pacific","name":"Pacific GT","root":Root,
	"track":.814,"front":-1.475,"rear":1.227,"radius":.328,
	"hinge":Vector3(.875,.69,-.823),"width":1.29,
	"column":Vector3(-.379,.891,-.403),"eye":Vector3(-.379,1.156,.069),
	"blade":Vector3(.31,.933,-1.016),"slope":.81,
	"nose":Vector3(.66,.66,-2.10),"seat":Vector3(-.379,.228,.064),
	"extent":Vector3(1.075,1.52,2.25),"mass":1580.,"drive":.28,"power":1.
}
var car
var spec: Dictionary
var parts: Dictionary
var lining:=ORMMaterial3D.new()
var instances: Array[MeshInstance3D]=[]
var distant:=false
var clock:=0.
var live: Node3D

func _read(far: bool):
	var tier: String="far" if far else ("mobile" if Visual.mobile() else "pc")
	var donor: Node=load(spec.root+tier+".glb").instantiate()
	parts.clear()
	for p: MeshInstance3D in donor.find_children("*","MeshInstance3D",true,false):
		parts[str(p.name)]=p.mesh
	donor.free()

func _part(label: String,finish: Material,owner_node: Node3D):
	var m:=MeshInstance3D.new()
	m.name=label
	m.mesh=parts.get(label)
	m.material_override=finish
	if finish==car.glass or owner_node!=live: m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	owner_node.add_child(m)
	instances.append(m)
	return m

func _process(dt: float):
	clock-=dt
	if clock>0.: return
	clock=.18
	var camera:=get_viewport().get_camera_3d()
	if not camera: return
	var gap:=camera.global_position.distance_squared_to(global_position)
	var far: bool=not car.occupied and not car.swinging and gap>(36.*36. if distant else 46.*46.)
	if far!=distant: set_far(far)

func set_far(value: bool):
	if distant==value: return
	distant=value
	_read(value)
	for m in instances:
		m.mesh=parts.get(str(m.name))
		if m.name.begins_with("Rim"):
			# Older far tyres have asymmetric bounds after simplification.
			m.position.y=-m.mesh.get_aabb().position.y-car.Handling.RADIUS
	for group in car.blades+car.pedals+[car.gauge]: group.visible=not value

func build(vehicle,model: Dictionary):
	car=vehicle
	spec=model
	live=Node3D.new()
	live.name="Chassis"
	add_child(live)
	_read(false)
	lining.albedo_texture=load(spec.root+"liner.png")
	lining.normal_enabled=true
	lining.normal_texture=load(spec.root+"liner_gl.png")
	lining.orm_texture=load(spec.root+"liner_orm.png")
	lining.ao_enabled=true
	lining.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_part("Coach",car.paint,live)
	_part("Trim",lining,live)
	if parts.has("Plate"): _part("Plate",car.metal,live)
	_part("Panes",car.glass,live)
	_part("Beam",car.light_material,live)
	_part("Tail",car.tail_material,live)
	for side in [-1,1]:
		var s: String="L" if side<0 else "R"
		var hinge:=Node3D.new()
		hinge.name="DriverDoor" if side<0 else "PassengerDoor"
		hinge.position=spec.hinge*Vector3(side,1,1)
		add_child(hinge)
		car.leaves[side]=hinge
		var group:=Node3D.new()
		hinge.add_child(group)
		group.position=-hinge.position
		_part("Leaf"+s,car.paint,group)
		_part("Inner"+s,lining,group)
		_part("Light"+s,car.glass,group)
		var volume:=Motion._body(hinge,"DoorVolume")
		Motion._box(volume,Vector3(-.044*side,.13,spec.width*.5),Vector3(.156,.86,spec.width))
		for axle in [spec.front,spec.rear]:
			var support:=Node3D.new()
			support.position=Vector3(side*spec.track,car.Handling.HEIGHT,axle)
			add_child(support)
			car.wheels.append(support)
			var rim: MeshInstance3D=_part("Rim"+s,lining,support)
			rim.position.y=spec.radius-car.Handling.RADIUS
		var lamp:=OmniLight3D.new()
		lamp.position=spec.nose*Vector3(side,1,1)
		lamp.light_color=Color("e1e9ff")
		lamp.omni_range=5.9
		lamp.light_energy=.71
		lamp.shadow_enabled=false
		lamp.visible=false
		add_child(lamp)
		car.head.append(lamp)
	add_child(car.column)
	car.column.position=spec.column
	_part("Steer",lining,car.column)
	_instruments()

func _instruments():
	var rods=preload("res://native/coupe_model.gd").new()
	rods.car=car
	var axis: Vector3=spec.column
	add_child(car.gauge)
	car.gauge.position=axis+Vector3(0,.057,-.184)
	rods.rod([Vector3.DOWN*.008,Vector3.UP*.046],.003,car.tail_material,car.gauge)
	for side in [-1.,1.]:
		var pedal:=Node3D.new()
		add_child(pedal)
		car.pedals.append(pedal)
		pedal.position=axis+Vector3(side*.079,-.298,-.18)
		rods.rod([Vector3.ZERO,Vector3(0,-.11,.05)],.009,car.metal,pedal)
		car.box_piece(Vector3(0,-.128,.056),Vector3(.084 if side<0. else .047,.067,.014),car.rubber,pedal)
		var axis_node:=Node3D.new()
		axis_node.position=spec.blade*Vector3(side,1.,1.)+Vector3.RIGHT*.132
		axis_node.rotation.x=spec.slope
		add_child(axis_node)
		var blade:=Node3D.new()
		axis_node.add_child(blade)
		car.blades.append(blade)
		rods.rod([Vector3.ZERO,Vector3(-.175,.064,0)],.009,car.rubber,blade)
		rods.rod([Vector3(-.428,.052,0),Vector3(.077,.072,0)],.011,car.rubber,blade)
		rods.batch_materials(blade,[])

const FIT := "res://assets/transport/road/fittings/"
const Atlas = preload("res://native/morozov_surface_detail.gd")

# The scene donor can be released immediately. Only meshes actually placed
# on this vehicle and one common set of photo plates remain referenced.
static func fittings(tier: String) -> Dictionary:
	var donor: Node = load(FIT+tier+".glb").instantiate()
	var result := {}
	for part: MeshInstance3D in donor.find_children("*","MeshInstance3D",true,false):
		result[str(part.name)] = part.mesh
	donor.free()
	return result

static func finish(tint: Color, lamp: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/transport/road/fittings/finish.gdshader")
	for plate in ["diff","nor_gl","arm"]:
		mat.set_shader_parameter(plate,Atlas.vram_plate("res://assets/interior_world/"+plate+".jpg",plate=="nor_gl"))
	mat.set_shader_parameter("trim",tint)
	mat.set_shader_parameter("light_color",lamp)
	return mat
