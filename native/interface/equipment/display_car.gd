extends Node3D
## A static mesh set for a parked alternative. No Coupe, registry, collision,
## wheels simulation, motor, camera, inventory, or global resource override.
const Shell=preload("res://native/transport/garage/coach.gd")
const Fleet=preload("res://native/transport/garage/catalog.gd")
const Options=preload("options.gd")
var spec:Dictionary

func prepare(source,index:int,style:Dictionary,record:Dictionary)->bool:
	spec=Fleet.Fleet[index]
	var factory:=Shell.new()
	factory.car=source
	factory.spec=spec
	factory.live=self
	factory._read(false)
	factory._palette()
	factory.body_finish.shader=preload("res://native/transport/garage/sheetmetal_double.gdshader")
	factory.body_finish.set_shader_parameter("enamel",Color(Fleet.Paint[index]))
	factory.body_finish.set_shader_parameter("axles",Vector2(spec.front,spec.rear))
	if record:
		factory.body_finish.set_shader_parameter("residue",Vector2(record.dirt,record.salt))
		if factory.cockpit_finish:factory.cockpit_finish.set_shader_parameter("fuel",record.fuel)
	var parts:Dictionary={"Coach":factory.body_finish,"Trim":factory.lining,"Panes":source.glass,
		"LeafL":factory.body_finish,"LeafR":factory.body_finish,"InnerL":factory.lining,"InnerR":factory.lining,
		"LightL":source.glass,"LightR":source.glass,"Beam":source.light_material,"Tail":source.tail_material}
	for id in parts:
		if not factory.parts.has(id):
			factory.free()
			return false
		factory._part(id,parts[id],self)
	var wheel=factory._part("Steer",factory.cockpit_finish if factory.cockpit_finish else source.rubber,self)
	wheel.position=spec.column
	# The parked car has no ticking instruments. Position the physical
	# instrument shell and vent clamp from the same calibrated mount.
	factory.instrument=factory._detail("Instrument",self)
	factory.instrument.position=spec.column+factory.MOUNTS[spec.key][0]
	factory.instrument.rotation=Vector3(-.14,-.23,0.)
	if factory.cockpit_finish:preload("res://native/transport/garage/cradle.gd").attach(factory)
	for side in [-1,1]:
		var suffix:="L" if side<0 else "R"
		for z in [spec.front,spec.rear]:
			var mount:=Node3D.new()
			add_child(mount)
			mount.position=Vector3(side*spec.track,spec.radius,z)
			var rim=factory._part("Rim"+suffix,source.rubber,mount)
			factory._part("Hub"+suffix,source.metal,rim)
			factory._detail("Brake"+suffix,mount)
	for id in ["Reveal_"+spec.key,"Weatherseal"]:
		if factory.parts.has(id):factory._detail(id,self)
	if spec.key=="courier":
		factory._hold()
	Options.apply(factory,style)
	factory.free()
	return true
