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
	var kit := fittings(tier)
	for key: String in kit:
		if key in ["Relay","Ferry","Exchange","Express","Belfry"]: continue
		if key in ["Hold","Belts","Drawer","Trunk"] and spec.key!="courier": continue
		parts[key] = kit[key]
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
	var far: bool=not car.occupied and not car.swinging and not extended() and gap>(36.*36. if distant else 46.*46.)
	if far!=distant: set_far(far)

func set_far(value: bool):
	if distant==value: return
	distant=value
	_read(value)
	_maps(value)
	for m in instances:
		m.mesh=parts.get(str(m.name))
		if m.name.begins_with("Rim"):
			# Older far tyres have asymmetric bounds after simplification.
			m.position.y=-m.mesh.get_aabb().position.y-car.Handling.RADIUS
			m.get_parent().get_child(1).position.y = m.position.y
	for group in car.blades+car.pedals+[car.gauge]: group.visible=not value

func build(vehicle,model: Dictionary):
	car=vehicle
	spec=model
	live=Node3D.new()
	live.name="Chassis"
	add_child(live)
	_read(false)
	var mount: Array = MOUNTS[spec.key]
	fabric = finish(Color(mount[3]),Color(mount[4]))
	_maps(false)
	screen.shader = preload("res://assets/transport/road/fittings/rain.gdshader")
	screen.set_shader_parameter("slope",spec.slope)
	screen.set_shader_parameter("hinge",spec.blade)
	lining.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_part("Coach",car.paint,live)
	_part("Trim",lining,live)
	if parts.has("Plate"): _part("Plate",car.metal,live)
	_part("Panes",screen,live).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
			var brake := _detail("Brake"+s,support)
			brake.position.y = rim.position.y
			brake.visibility_range_end = 17.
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
	if spec.key=="courier": _hold()

# Calibrated against the top of the centre stack, light lens and wheel
# barrel of each donor. Offsets relative to steering column except optics.
const MOUNTS := {
	"pacific":[Vector3(.43,.141,-.244),Vector3(.655,.666,-2.005),-.62,"4b696c","9ce4fa"],
	"saloon":[Vector3(.436,.088,-.363),Vector3(.659,.681,-2.196),-.7,"69534a","ffdb9c"],
	"courier":[Vector3(.445,.15,-.263),Vector3(.722,.876,-2.616),-.19,"476783","bdedca"],
	"country":[Vector3(.43,.224,-.257),Vector3(.789,.892,-1.894),-.62,"6b533f","ffb782"]
}
var details: Array[MeshInstance3D] = []
var fabric: ShaderMaterial
var screen := ShaderMaterial.new()
var last_speed := -1
var film := 0.
var instrument: MeshInstance3D
var shutter: AudioStreamPlayer3D

func _detail(label: String, parent: Node3D, mat: Material = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = label
	m.set_meta("source",label)
	m.mesh = parts[label]
	m.material_override = mat if mat else fabric
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	details.append(m)
	return m

func _maps(far: bool):
	lining.albedo_texture = load(spec.root+"liner.png") if not far or spec.key!="pacific" else null
	lining.normal_enabled = not far
	lining.normal_texture = null if far else load(spec.root+"liner_gl.png")
	lining.orm_texture = null if far else load(spec.root+"liner_orm.png")
	lining.ao_enabled = not far
	for m in details:
		m.mesh = parts.get(m.get_meta("source"))
	for plate in ["diff","nor_gl","arm"]:
		fabric.set_shader_parameter(plate,null if far else Atlas.vram_plate("res://assets/interior_world/"+plate+".jpg",plate=="nor_gl"))

func _instruments():
	var rods=preload("res://native/coupe_model.gd").new()
	rods.car=car
	var axis: Vector3=spec.column
	var mount: Array = MOUNTS[spec.key]
	instrument = _detail("Instrument",live)
	instrument.position = axis+mount[0]
	instrument.rotation.x = -.14
	instrument.rotation.y = -.23
	instrument.add_child(car.gauge)
	car.gauge.position = Vector3(-.067,0,.019)
	_detail("Pointer",car.gauge)
	for side in [-1.,1.]:
		var projector := _detail("Projector",live)
		projector.position = mount[1]*Vector3(side,1.,1.)
		projector.rotation.y = mount[2]*side
		projector.visibility_range_end = 24.
		var pedal := _detail("BrakePedal" if side<0 else "Throttle",live)
		car.pedals.append(pedal)
		pedal.position=axis+Vector3(side*.079,-.298,-.18)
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
	sync(0.)

func click():
	if not shutter:
		shutter = AudioStreamPlayer3D.new()
		shutter.stream = preload("res://assets/transport/door.ogg")
		shutter.volume_db = -17.
		shutter.max_distance = 14.
		shutter.unit_size = 3.
		shutter.tree_exiting.connect(shutter.stop)
		add_child(shutter)
	shutter.position = car.leaves[car.swinging].position if car.swinging else Vector3(0,1,2.84)
	shutter.pitch_scale = .87 if spec.key=="courier" else 1.12
	shutter.play()

func sync(dt: float):
	var speed := clampi(roundi(absf(car.velocity)*3.6),0,999)
	if last_speed!=speed:
		fabric.set_shader_parameter("kmh",speed)
		last_speed = speed
	if car.damp or film>0.:
		film = move_toward(film,1. if car.damp else 0.,dt*(1.4 if car.damp else .48))
		screen.set_shader_parameter("wet",film)
		screen.set_shader_parameter("phase",car.sweep)
	# Do not attenuate the other cars or the world mix.
	for voice: AudioStreamPlayer3D in [car.audio.motor,car.audio.contact]:
		if voice:
			voice.max_db = -4. if car.cockpit else 3.
			voice.attenuation_filter_cutoff_hz = 2200. if car.cockpit else 6200.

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

# The load travels on a captive slide. Its inertial displacement is local to
# the tray. One fixed-size state, no detached body or world save registry.
var gates: Array[Node3D] = []
var tray: MeshInstance3D
var trunk: MeshInstance3D
var belts: MeshInstance3D
var deployed := false
var travel := 0.
var offset := Vector2.ZERO
var inertia := Vector2.ZERO
const STROKE := 1.42

func _hold():
	for side in [-1,1]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side*.718,1.42,2.913)
		live.add_child(pivot)
		gates.append(pivot)
		for key: String in ["Coach","Trim","Panes"]:
			var mat: Material = car.paint if key=="Coach" else (lining if key=="Trim" else car.glass)
			var section := _detail("Gate"+key+("L" if side<0 else "R"),pivot,mat)
			section.position = -pivot.position
	_detail("Hold",live)
	tray = _detail("Drawer",live)
	trunk = _detail("Trunk",tray)
	belts = _detail("Belts",tray)
	_pose_bay()

func _pose_bay():
	var angle := 1.612*smoothstep(0.,.62,travel)
	gates[0].rotation.y = -angle
	gates[1].rotation.y = angle
	tray.position = Vector3(0,.729,2.34+1.03*smoothstep(.65,STROKE,travel))
	trunk.position = Vector3(offset.x,0.,offset.y)
	belts.visible = car.strapped

func extended() -> bool:
	return deployed or travel>0.

func reset_bay():
	if not tray: return
	travel = 0.
	deployed = false
	inertia = Vector2.ZERO
	offset = Vector2.ZERO
	_pose_bay()

func load_step(dt: float, acceleration: float, lateral: float):
	if car.strapped: return
	inertia += (Vector2(lateral,acceleration).limit_length(15.)-offset*18.-inertia*6.)*dt
	offset += inertia*dt
	for i in 2:
		var bound := .081 if i==0 else .073
		if absf(offset[i])>bound:
			offset[i] = signf(offset[i])*bound
			inertia[i] *= -.16
	trunk.position = Vector3(offset.x,0.,offset.y)

func _bay_clear(walker: Vector3) -> bool:
	var local := to_local(walker)
	if absf(local.x)<1.23 and local.z>2.43 and local.z<4.22 and absf(local.y)<2.3: return false
	var frame := Basis(Vector3.UP,car.heading)
	var at: Vector3 = car.position+frame.z*3.295
	# Full aperture including the inner return of the CARLA door skins.
	return not car.Handling.blocked(car,at,frame.x,frame.z,Vector3(.994,2.29,.549))

func operate(walker: Vector3) -> bool:
	if travel>0. and travel<STROKE: return false
	if deployed and to_local(walker).x<0.:
		car.strapped = not car.strapped
		inertia = Vector2.ZERO
		offset = Vector2.ZERO
		_pose_bay()
	else:
		if not _bay_clear(walker): return false
		deployed = not deployed
	click()
	return true

func advance_bay(dt: float, walker: Vector3):
	if not extended(): return
	if walker.distance_squared_to(car.position)>36.: deployed = false
	var target := STROKE if deployed else 0.
	if target==travel or not _bay_clear(walker): return
	travel = move_toward(travel,target,dt)
	_pose_bay()
