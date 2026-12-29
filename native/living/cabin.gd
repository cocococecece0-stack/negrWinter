extends RefCounted
## One shared cabin per fleet. Keep the contact proxy, wheels and headlight
## cone independent of sprung body motion.
const Kit = preload("res://native/architecture_mesh.gd")
const TRIM = Color("292934")
const HIDE = Color("684c40")
const LIGHT = Color("ffc984")

static func build() -> Mesh:
	var m := Kit.new()
	m.lod_error = .035
	m.box(Vector3(0,.563,.103),Vector3(1.58,.064,1.89),TRIM,Kit.CLOTH)
	m.box(Vector3(0,.959,-.632),Vector3(1.514,.183,.387),TRIM,Kit.CLOTH)
	m.box(Vector3(0,.957,1.018),Vector3(1.412,.165,.491),TRIM,Kit.CLOTH)
	for s in [-1.,1.]:
		m.box(Vector3(s*.762,.8,.076),Vector3(.053,.46,1.978),TRIM,Kit.CLOTH)
		for back in [false,true]:
			m.pose = Transform3D(Basis(Vector3.RIGHT,-.18),Vector3(s*.358,.711,.748 if back else .108))
			m.box(Vector3(0,.245,0),Vector3(.451,.517,.114),HIDE,Kit.CLOTH)
			m.box(Vector3(0,.551,0),Vector3(.24,.161,.123),TRIM,Kit.CLOTH)
			for edge in [-1.,1.]:
				m.box(Vector3(edge*.206,.246,-.07),Vector3(.059,.424,.098),TRIM,Kit.CLOTH)
				m.taper(Vector3(edge*.073,.472,0),.093,.008,.008,LIGHT,Kit.METAL)
			m.fine_detail = true
			for j in 5:
				m.box(Vector3(0,.137+j*.068,-.056),Vector3(.356,.059,.017),HIDE.lightened(.09),Kit.CLOTH)
			m.fine_detail = false
	m.pose = Transform3D.IDENTITY
	m.beam(Vector3(-.358,1.07,-.361),Vector3(-.358,.928,-.561),.058,.059,TRIM)
	for i in 16:
		var a := TAU*i/16.
		var b := TAU*(i+1)/16.
		var hub := Vector3(-.358,1.07,-.361)
		m.beam(hub+Vector3(.164*cos(a),.156*sin(a),-.045*sin(a)),hub+Vector3(.164*cos(b),.156*sin(b),-.045*sin(b)),.022,.022,TRIM)
	m.box(Vector3(0,1.337,-.427),Vector3(.231,.067,.035),TRIM,Kit.METAL)
	m.beam(Vector3(0,1.337,-.427),Vector3(0,1.403,-.51),.023,.023,TRIM)
	return m.bake()

static func tick(actor: MeshInstance3D, axle: MeshInstance3D, state: Vector4, turn: float, dt: float, clock: float, rain: bool):
	var last: float = actor.get_meta("speed",state.y)
	var accel := clampf((state.y-last)/maxf(.001,dt),-6.,3.)
	actor.set_meta("speed",state.y)
	var corner := turn>0. and turn!=PI
	var steering := move_toward(float(actor.get_meta("steering",0.)),float(corner),dt*5.)
	actor.set_meta("steering",steering)
	axle.set_instance_shader_parameter("steer",steering)
	var pitch := accel*.0046
	var roll := -steering*minf(state.y,3.)*.013
	actor.rotation = actor.rotation.lerp(Vector3(pitch,0.,roll),1.-exp(-9.*dt))
	actor.position.y = -.007*absf(actor.rotation.x)*32.+minf(state.y*.001,.005)*sin(state.z*1.42)
	var coat: ShaderMaterial = actor.get_surface_override_material(0)
	var blink := corner and fposmod(clock,.78)<.395
	if blink!=bool(actor.get_meta("blink",false)):
		actor.set_meta("blink",blink)
		coat.set_shader_parameter("indicator",float(blink))
	var phase := float(actor.get_meta("phase",0.))
	if rain or phase>0.:
		phase = fposmod(phase+dt*4.62,TAU) if rain else minf(TAU,phase+dt*5.6)
		if phase>=TAU: phase = 0.
		actor.set_meta("phase",phase)
		coat.set_shader_parameter("sweep",.5-.5*cos(phase))

static func park(actor: MeshInstance3D, axle: MeshInstance3D):
	# Both LODs share the same paint. Clear the previous turn before
	# handing over to the distant body, even when the route wraps.
	actor.remove_meta("speed")
	actor.set_meta("blink",false)
	actor.set_meta("phase",0.)
	actor.set_meta("steering",0.)
	axle.set_instance_shader_parameter("steer",0.)
	var coat: ShaderMaterial = actor.get_surface_override_material(0)
	coat.set_shader_parameter("indicator",0.)
	coat.set_shader_parameter("sweep",0.)
