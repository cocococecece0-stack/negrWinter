extends Node3D
## Metres, +Y up, -Z forward. All shell meshes share the chassis origin except
## the column and rims. The suspension retains PR99's virtual contact datums.
const Root="res://assets/transport/pacific/"
const Motion=preload("res://native/transport/carriage.gd")
const Visual=preload("res://native/morozov_visual_profile.gd")
const Lifetime=preload("res://native/cinematics_v2/voice_lifetime.gd")
const GT={
	"key":"pacific","name":"Pacific GT","root":Root,
	"track":.814,"front":-1.475,"rear":1.227,"radius":.328,
	"hinge":Vector3(.875,.69,-.823),"width":1.29,
	"column":Vector3(-.379,.874,-.425),"eye":Vector3(-.379,1.128,-.013),
	"blade":Vector3(.31,.981,-.893),"slope":1.042,
	"nose":Vector3(.66,.66,-2.10),"seat":Vector3(-.379,.228,.064),
	"extent":Vector3(1.075,1.52,2.25),"mass":1580.,"drive":.28,"power":1.
}
var car
const Onboard = preload("../onboard.gd")
var spec: Dictionary
var parts: Dictionary
var lining: Material = ORMMaterial3D.new()
var cockpit_finish:ShaderMaterial
var cockpit_last_fuel:=-1.
var instances: Array[MeshInstance3D]=[]
var body_finish:=ShaderMaterial.new()
var distant:=false
var clock:=0.
var live: Node3D
var cabin=preload("cabin_v4.gd").new()

# Only two near interior parts per profile. Share the immutable adjusted
# meshes between a parked preview and the driving car, never the materials.
static var cabin_parts:={}
static func _gt_part(key:String,src:Mesh,part:StringName)->Mesh:
	if cabin_parts.has(key):return cabin_parts[key]
	var result:=ArrayMesh.new()
	for i in src.get_surface_count():
		var buffers:Array=src.surface_get_arrays(i)
		var vertices:PackedVector3Array=buffers[Mesh.ARRAY_VERTEX]
		for j in vertices.size():
			var v:=vertices[j]
			if part==&"Steer":
				# The IK solver reads the same diameter as the driver sees.
				v*=.925
			elif v.y>.975 and v.y<1.29 and v.z<-.18 and absf(v.x)>.50:
				# Ease the inner edge of the A-pillar liner towards the
				# outer frame. Die off at both ends and the side seal.
				# Coordinates in chassis metres, sampled on PC and Mobile.
				var u:=absf(v.x)+.48*(v.y-1.12)
				var t:=smoothstep(.555,.625,u)*(1.-smoothstep(.644,.707,u))
				t*=smoothstep(.98,1.075,v.y)*(1.-smoothstep(1.205,1.28,v.y))
				t*=1.-smoothstep(.085,.155,absf(v.z+.49-1.88*(v.y-1.12)))
				v.x+=signf(v.x)*.018*t
				v.z-=.009*t
			vertices[j]=v
		buffers[Mesh.ARRAY_VERTEX]=vertices
		result.add_surface_from_arrays(src.surface_get_primitive_type(i),buffers)
		result.surface_set_material(i,src.surface_get_material(i))
	cabin_parts[key]=result
	return result

func _read(far: bool):
	var tier: String="far" if far else ("mobile" if Visual.mobile() else "pc")
	var donor: Node=load("res://assets/vehicles/hero_v4/"+spec.key+"/"+tier+".glb").instantiate()
	parts.clear()
	var kit := fittings(tier)
	for key: String in kit:
		if key in ["Relay","Ferry","Exchange","Express","Belfry"]: continue
		if key in ["Hold","Belts","Drawer","Trunk"] and spec.key!="courier": continue
		parts[key] = kit[key]
	for p: MeshInstance3D in donor.find_children("*","MeshInstance3D",true,false):
		parts[str(p.name)]=p.mesh
		if spec.key=="pacific" and not far and p.name in [&"Steer",&"Trim"]:
			parts[str(p.name)]=_gt_part(tier+str(p.name),p.mesh,p.name)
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

func _exit_tree():
	cabin.release_lens()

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

func _palette():
	var mount: Array = MOUNTS[spec.key]
	var dial:=Color(mount[4])
	if spec.key=="pacific":dial=Color("eee3cc")
	elif spec.key=="saloon":dial=Color("ffb66b")
	fabric = finish(Color(mount[3]),dial)
	if spec.key in ["pacific","saloon"]:
		cockpit_finish=ShaderMaterial.new()
		cockpit_finish.shader=preload("trim_reference.gdshader")
		cockpit_finish.set_shader_parameter("profile",1 if spec.key=="saloon" else 2)
		lining=cockpit_finish
	_maps(false)
	if spec.has("trim_atlas"): lining=fabric

func build(vehicle,model: Dictionary):
	car=vehicle
	spec=model
	live=Node3D.new()
	live.name="Chassis"
	add_child(live)
	_read(false)
	_palette()
	screen.shader = preload("res://assets/transport/road/fittings/rain.gdshader")
	screen.set_shader_parameter("slope",spec.slope)
	screen.set_shader_parameter("phase",0.)
	screen.set_shader_parameter("wet",0.)
	screen.set_shader_parameter("hinge",spec.blade)
	if spec.has("trim_atlas"): lining = fabric
	elif not cockpit_finish: lining.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var reveal: String = "Reveal_"+spec.key
	if parts.has(reveal):
		_detail(reveal,live)
		if not spec.has("trim_atlas") and not cockpit_finish: lining.cull_mode = BaseMaterial3D.CULL_DISABLED
	car.paint.cull_mode = BaseMaterial3D.CULL_DISABLED if parts.has(reveal) else BaseMaterial3D.CULL_BACK
	# Preserve authored back-face visibility. All body panels share this one
	# native PBR pass so damage splits and open doors keep the same finish.
	body_finish.shader=preload("sheetmetal_double.gdshader") if parts.has(reveal) else preload("sheetmetal.gdshader")
	body_finish.set_shader_parameter("enamel",car.paint.albedo_color)
	body_finish.set_shader_parameter("axles",Vector2(spec.front,spec.rear))
	_part("Coach",body_finish,live)
	_part("Trim",lining,live)
	var tag := StandardMaterial3D.new()
	tag.albedo_texture = load("res://assets/vehicles/hero_v4/M481.png")
	tag.roughness = .49
	tag.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_detail("Plate",live,tag)
	_detail("PlateSurround",live,car.rubber)
	if parts.has("Weatherseal"): _detail("Weatherseal",live,car.rubber)
	car.paint.clearcoat = .12
	car.paint.metallic = .32
	car.paint.metallic_specular = .36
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
		_part("Leaf"+s,body_finish,group)
		_part("Inner"+s,lining,group)
		_part("Light"+s,car.glass,group)
		var volume:=Motion._body(hinge,"DoorVolume")
		Motion._box(volume,Vector3(-.044*side,.13,spec.width*.5),Vector3(.156,.86,spec.width))
		for axle in [spec.front,spec.rear]:
			var support:=Node3D.new()
			support.position=Vector3(side*spec.track,car.Handling.HEIGHT,axle)
			add_child(support)
			car.wheels.append(support)
			var rim: MeshInstance3D=_part("Rim"+s,car.rubber,support)
			_part("Hub"+s,car.metal,rim)
			rim.position.y=spec.radius-car.Handling.RADIUS
			var brake := _detail("Brake"+s,support)
			brake.position.y = rim.position.y
			brake.visibility_range_end = 17.
		var lamp:=SpotLight3D.new()
		lamp.position=spec.nose*Vector3(side,1,1)
		lamp.light_color=Color("e1e9ff")
		lamp.spot_attenuation=1.35
		lamp.spot_angle_attenuation=1.7
		lamp.shadow_enabled=false
		lamp.visible=false
		add_child(lamp)
		car.head.append(lamp)
	car.focus_lamps(false)
	add_child(car.column)
	car.column.position=spec.column
	_part("Steer",cockpit_finish if cockpit_finish else car.rubber,car.column)
	_instruments()
	if spec.key=="courier": _hold()
	# At initial construction the host has not installed its slot yet.
	# A model switch creates a new visual coach, never a second controller.
	_bind_appearance.call_deferred()

func _bind_appearance():
	if not is_inside_tree() or not is_instance_valid(car):return
	var host:Node=car.get_parent()
	while host and not host.get("causal"):host=host.get_parent()
	if not host:return
	var world=host.get("causal").world
	var update:=_read_appearance.bind(world)
	if not world.timeline_loaded.is_connected(update):world.timeline_loaded.connect(update)
	_read_appearance(world)

func _read_appearance(world):
	if not is_inside_tree() or not is_instance_valid(world):return
	var store=load("res://native/interface/equipment/appearance.gd")
	var row:Dictionary=store.read(world).get("vehicles",{}).get(spec.key,store.Options.DEFAULT)
	store.Options.apply(self,row)

# Calibrated against the top of the centre stack, light lens and wheel
# barrel of each donor. Offsets relative to steering column except optics.
const MOUNTS := {
	"swiftlet":[Vector3(.322,.127,-.163),Vector3(.555,.85,-1.508),-.38,"456561","ffce93"],
	"livery":[Vector3(.332,.12,-.159),Vector3(.565,.682,-2.534),-.37,"524643","ffc466"],
	"porter":[Vector3(.315,.105,-.256),Vector3(.607,.88,-2.122),-.07,"435765","ffe797"],
	"vector":[Vector3(.339,.108,-.109),Vector3(.706,.829,-2.071),-.57,"5e4755","ffca86"],
	"pacific":[Vector3(.43,.158,-.222),Vector3(.655,.666,-2.005),-.62,"4b696c","ffbc69"],
	"saloon":[Vector3(.436,.088,-.363),Vector3(.659,.681,-2.196),-.7,"69534a","ffdb9c"],
	"courier":[Vector3(.445,.15,-.263),Vector3(.722,.876,-2.616),-.19,"476783","bdedca"],
	"country":[Vector3(.43,.224,-.257),Vector3(.789,.892,-1.894),-.62,"6b533f","ffb782"]
}
# Cubic centre section and even lateral terms fitted to 13 blade
# angles on the actual Panes mesh. Units are metres and radians.
const GLASS := {
	"swiftlet":[Vector4(-.821007,1.554418,1.429604,-3.730679),Vector4(.094107,1.067936,-.457059,-.145738)],
	"livery":[Vector4(-1.33767,1.784442,-.073723,1.764031),Vector4(.320943,.214331,1.54809,.098285)],
	"porter":[Vector4(-1.969191,.467328,.35426,-.341882),Vector4(.091158,.420097,-1.712086,-.061315)],
	"vector":[Vector4(-1.084903,2.160392,-3.197845,18.178068),Vector4(.180117,.625681,-2.16739,.413994)],
	"pacific":[Vector4(-.89279,1.50695,.47217,-.98890),Vector4(.23801,-.15574,3.07016,-.04881)],
	"saloon":[Vector4(-1.25035,1.30565,1.25133,-1.06234),Vector4(.41892,.59005,-1.23098,-.26906)],
	"courier":[Vector4(-2.04905,.91706,.03031,.31613),Vector4(.16003,.06763,-.26095,.02254)],
	"country":[Vector4(-.92738,1.08204,.19220,.30082),Vector4(.16936,.32272,-.04402,.06274)]
}
var wiping: Array[ShaderMaterial] = []
var details: Array[MeshInstance3D] = []
var fabric: ShaderMaterial
var screen := ShaderMaterial.new()
var last_speed := -1
var film := 0.
var frost:=0.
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
	if cockpit_finish:
		var atlas:String=spec.get("atlas",spec.root)
		cockpit_finish.set_shader_parameter("close_detail",not far)
		cockpit_finish.set_shader_parameter("liner_diff",null if far else load(atlas+"liner.png"))
		cockpit_finish.set_shader_parameter("liner_normal",null if far else load(atlas+"liner_gl.png"))
		cockpit_finish.set_shader_parameter("liner_orm",null if far else load(atlas+"liner_orm.png"))
	elif not spec.has("trim_atlas"):
		var atlas: String = spec.get("atlas",spec.root)
		lining.albedo_texture = load(atlas+"liner.png") if not far or spec.key!="pacific" else null
		lining.normal_enabled = not far
		lining.normal_texture = null if far else load(atlas+"liner_gl.png")
		lining.orm_texture = null if far else load(atlas+"liner_orm.png")
		lining.ao_enabled = not far
	for m in details:
		m.mesh = parts.get(m.get_meta("source"))
	for plate in ["diff","nor_gl","arm"]:
		fabric.set_shader_parameter(plate,null if far else Atlas.vram_plate("res://assets/interior_world/"+plate+".jpg",plate=="nor_gl"))

# Pad drop from seated hips, projection forward of column, lateral knee pole.
# Measured against each Trim, in metres except the dimensionless pole.
const FOOTWELL:={
	"pacific":Vector3(.108,.538,.58), "saloon":Vector3(.064,.46,.67),
	"courier":Vector3(.306,.22,.58), "country":Vector3(.126,.50,.58),
	"swiftlet":Vector3(.162,.10,.58), "livery":Vector3(.048,.26,1.),
	"porter":Vector3(.064,.36,1.), "vector":Vector3(.048,.28,1.),
}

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
		# Pedal mesh origin is the suspended hinge, 13 cm above its pad.
		# Place the pad in the footwell, not at the steering column height.
		var footwell:Vector3=FOOTWELL[spec.key]
		pedal.position=Vector3(axis.x+side*.096,spec.seat.y+.302-footwell.x+.13,axis.z-footwell.y)
		var axis_node:=Node3D.new()
		axis_node.position=spec.blade*Vector3(side,1.,1.)+Vector3.RIGHT*.132
		axis_node.rotation.x=spec.slope
		add_child(axis_node)
		var blade:=Node3D.new()
		axis_node.add_child(blade)
		car.blades.append(blade)
		rods.rod([Vector3.ZERO,Vector3(-.175,.064,0)],.009,car.rubber,blade)
		var edge := []
		for i in 6:
			var x := lerpf(-.428,.05,i*.2)
			edge.append(Vector3(x,.069+.04*x,0))
		rods.rod(edge,.007,car.rubber,blade)
		rods.batch_materials(blade,[])
		var w := ShaderMaterial.new()
		w.shader = preload("res://assets/transport/road/fittings/blade.gdshader")
		w.set_shader_parameter("profile",GLASS[spec.key][0])
		w.set_shader_parameter("curve",GLASS[spec.key][1])
		w.set_shader_parameter("pivot",axis_node.position)
		w.set_shader_parameter("rise",tan(spec.slope))
		w.set_shader_parameter("joint",axis_node.basis)
		wiping.append(w)
		var strip := blade.get_child(0) as MeshInstance3D
		strip.material_override = w
		strip.extra_cull_margin = .23
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sync(0.)

func click():
	if not shutter:
		shutter = AudioStreamPlayer3D.new()
		shutter.stream = preload("res://native/core/packs/district.gd").door()
		shutter.volume_db = -17.
		shutter.max_distance = 14.
		shutter.unit_size = 3.
		Lifetime.track(get_tree())
		shutter.tree_exiting.connect(Lifetime.release.bind(shutter), CONNECT_ONE_SHOT)
		add_child(shutter)
	shutter.position = car.leaves[car.swinging].position if car.swinging else Vector3(0,1,2.84)
	shutter.pitch_scale = .87 if spec.key=="courier" else 1.12
	shutter.play()

func sync(dt: float):
	pilot(car.occupied and not car.swinging)
	var speed := clampi(roundi(absf(car.velocity)*3.6),0,999)
	if last_speed!=speed:
		fabric.set_shader_parameter("kmh",speed)
		if cockpit_finish:cockpit_finish.set_shader_parameter("kmh",float(speed))
		last_speed = speed
	if cockpit_finish and not car.registry.current.is_empty():
		var fuel:float=car.registry.current.fuel
		if absf(fuel-cockpit_last_fuel)>.001:
			cockpit_finish.set_shader_parameter("fuel",fuel)
			cockpit_last_fuel=fuel
	# A thin edge fringe survives a stroke while the visible centre clears.
	# Only read existing climate and wheel state. No independent weather clock.
	var freezing:bool=car.road_contact in [car.Handling.Road.SNOW,car.Handling.Road.ICE]
	if is_instance_valid(car.climate):freezing=car.climate.state.temperature<-.5
	if not distant and (freezing or frost>0.):
		var cold:float=1. if freezing and car.damp and not covered else 0.
		var level:=move_toward(frost,cold,dt*(.24 if cold>0. else .49))
		if level!=frost:
			frost=level
			screen.set_shader_parameter("frost",level)
	if car.damp or film>0.:
		film = move_toward(film,1. if car.damp and not covered else 0.,dt*(1.4 if car.damp and not covered else .48))
		screen.set_shader_parameter("wet",film)
		screen.set_shader_parameter("phase",car.sweep)
		for i in wiping.size():
			var blade: Node3D = car.blades[i]
			wiping[i].set_shader_parameter("joint",blade.get_parent().basis*blade.basis)
	cabin.sample(self,dt)
	_sound(dt)

var rain: AudioStreamPlayer3D
var covered := false
var shelter_clock := 0.
var cabin_mix := 0.

func precipitation(dt: float, wet: bool) -> bool:
	if not wet:
		shelter_clock = 0.
		covered = false
		return false
	shelter_clock -= dt
	if shelter_clock<=0.:
		covered = false
		shelter_clock = .12
		var at: Vector3 = car.position+Basis(Vector3.UP,car.heading)*Vector3(0,spec.extent.y,spec.blade.z*.65)
		for entry in car.handling.vicinity.query(car.city,at,0.):
			var b: AABB = entry[0]
			if b.position.y<=at.y or b.position.y>at.y+14.: continue
			if b.size.x<1. or b.size.z<1.: continue
			if b.has_point(Vector3(at.x,b.position.y,at.z)) and entry[1].visible:
				covered = true
				break
	return not covered

func _sound(dt: float):
	if not car.occupied:
		if rain: rain.stop()
		cabin_mix = 0.
		return
	cabin_mix = move_toward(cabin_mix,float(car.cockpit),dt*4.)
	var target: bool = car.damp and not covered and not get_viewport().disable_3d
	if target and not rain:
		rain = AudioStreamPlayer3D.new()
		rain.position = spec.eye+Vector3.UP*.18
		rain.stream = load("res://assets/environment_sfx/roof.ogg")
		rain.unit_size = 3.
		rain.max_distance = 16.
		rain.volume_db = -60.
		rain.tree_exiting.connect(rain.stop)
		add_child(rain)
	if rain:
		var level := lerpf(-29.,-19.,cabin_mix) if target else -60.
		rain.volume_db = move_toward(rain.volume_db,level,dt*72.)
		if target and not rain.playing: rain.play()
		if not target and rain.volume_db<=-59.: rain.stop()
	var cutoff := lerpf(6200.,2200.,cabin_mix)
	var load := clampf(absf(car.velocity)/24.,0.,1.)
	if car.audio.motor:
		car.audio.motor.volume_db = -22.+load*6.-cabin_mix*4.
		car.audio.motor.attenuation_filter_cutoff_hz = cutoff
	if car.audio.contact:
		car.audio.contact.volume_db = -30.+load*13.+(4. if car.road_contact==car.Handling.Road.RAIN else 0.)-cabin_mix*6.
		car.audio.contact.attenuation_filter_cutoff_hz = cutoff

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
			var mat: Material = body_finish if key=="Coach" else (lining if key=="Trim" else car.glass)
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

# Use the actual campaign suit, helmet and gloves. Share the existing GPU
# meshes and skin. Only the seated ten-bone pose belongs to the car.
var driver: Skeleton3D
var helmet: MeshInstance3D
var gloves: Array[MeshInstance3D] = []
var grip_angle := INF

func _wear(source: MeshInstance3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = source.mesh
	part.material_override = source.material_override
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	driver.add_child(part)
	return part

func _accessory(joint: Node3D) -> MeshInstance3D:
	for child in joint.get_children():
		if child is MeshInstance3D: return _wear(child)
	return null

func _seat(hero):
	var suit: Skeleton3D = hero.rig
	driver = Skeleton3D.new()
	driver.name = "Driver"
	live.add_child(driver)
	for i in suit.get_bone_count():
		driver.add_bone(suit.get_bone_name(i))
		driver.set_bone_parent(i,suit.get_bone_parent(i))
		driver.set_bone_rest(i,suit.get_bone_rest(i))
	driver.reset_bone_poses()
	var mesh := _wear(hero.rig.mesh_node)
	mesh.skin = hero.rig.mesh_node.skin
	mesh.skeleton = ^".."
	mesh.custom_aabb = AABB(Vector3(-.42,-.28,-.93),Vector3(.84,2.18,1.24))
	var hip: Vector3 = spec.seat+Vector3(0,.302,-.025)
	driver.set_bone_pose_position(0,hip)
	driver.set_bone_pose_rotation(1,Quaternion(Vector3.RIGHT,-.105))
	helmet = _accessory(hero.head)
	helmet.position = hip+Vector3(0,.583,.039)
	helmet.rotation.x = -.052
	for i in 2:
		var side := "L" if i==0 else "R"
		var thigh := driver.find_bone("Thigh"+side)
		driver.set_bone_pose_rotation(thigh,Quaternion(Vector3.RIGHT,1.807))
		driver.set_bone_pose_rotation(driver.find_bone("Shin"+side),Quaternion(Vector3.RIGHT,-1.187))
		gloves.append(_accessory(hero.arms[i][1]))

func pilot(show_driver: bool):
	if not show_driver:
		if driver and driver.visible: driver.hide()
		return
	if not driver:
		var hero = car.get_parent().get("hero")
		if not hero or not hero.is_node_ready() or not hero.get("rig"): return
		_seat(hero)
	driver.show()
	helmet.visible = not car.cockpit
	# Slide the grip along the rim at full lock instead of crossing wrists.
	var angle := clampf(car.column.rotation.z,-.46,.46)
	if absf(angle-grip_angle)<.002: return
	grip_angle = angle
	var spine := driver.get_bone_global_pose(1)
	for i in 2:
		var side := "L" if i==0 else "R"
		var arm := driver.find_bone("UpperArm"+side)
		var fore := driver.find_bone("Forearm"+side)
		var shoulder := spine*driver.get_bone_rest(arm).origin
		var sign_x := -1. if i==0 else 1.
		var radius: float = parts.Steer.get_aabb().size.x*.46
		var target: Vector3 = spec.column+Basis(Vector3.BACK,angle)*Vector3(radius*sign_x,.033,.017)
		var axis := (target-shoulder).normalized()
		var reach := minf(.576,shoulder.distance_to(target))
		var rest := driver.get_bone_rest(fore).origin
		var a := rest.length()
		var along := (a*a-.29*.29+reach*reach)/maxf(2.*reach,.001)
		var bend := Vector3(.31*sign_x,-1.,0.).slide(axis).normalized()
		var elbow := shoulder+axis*along+bend*sqrt(maxf(0.,a*a-along*along))
		var upper := Basis(Quaternion(rest.normalized(),(elbow-shoulder).normalized()))
		var glove := Basis(Quaternion(Vector3.DOWN,(target-elbow).normalized()))
		driver.set_bone_pose_rotation(arm,(spine.basis.inverse()*upper).get_rotation_quaternion())
		driver.set_bone_pose_rotation(fore,(upper.inverse()*glove).get_rotation_quaternion())
		gloves[i].transform = Transform3D(glove,elbow)
