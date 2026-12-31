extends TextureRect
## A private tiny 3D stage, never a second copy of the game. Models are visual
## representations of live records, not items, and have no physics.
var stage:SubViewport
var object:Node3D
var light:OmniLight3D
var turn:=Vector2(-.38,-.12)
var kind:=""
var materials:={}
func paint(hex:String,rough:=.68,metal:=0.)->StandardMaterial3D:
	var key:=[hex,rough,metal]
	if materials.has(key):return materials[key]
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(hex)
	m.roughness=rough
	m.metallic=metal
	materials[key]=m
	return m
func mesh(shape:Mesh,p:Vector3,material:Material,parent:Node3D,rot:=Vector3.ZERO):
	var node:=MeshInstance3D.new()
	node.mesh=shape
	node.material_override=material
	node.position=p
	node.rotation=rot
	parent.add_child(node)
	return node
func box(extent:Vector3,p:Vector3,material:Material,parent:Node3D,rot:=Vector3.ZERO):
	var primitive:=BoxMesh.new()
	primitive.size=extent
	return mesh(primitive,p,material,parent,rot)
func disk(top:float,bottom:float,height:float,p:Vector3,material:Material,parent:Node3D,rot:=Vector3.ZERO):
	var shape:=CylinderMesh.new()
	shape.top_radius=top
	shape.bottom_radius=bottom
	shape.height=height
	shape.radial_segments=48
	shape.rings=1
	return mesh(shape,p,material,parent,rot)
func ring(radius:float,bore:float,p:Vector3,material:Material,parent:Node3D,rot:=Vector3.ZERO):
	var shape:=TorusMesh.new()
	shape.inner_radius=bore
	shape.outer_radius=radius
	shape.rings=24
	shape.ring_segments=10
	return mesh(shape,p,material,parent,rot)
func make(rect:Rect2):
	mouse_filter=MOUSE_FILTER_IGNORE
	expand_mode=EXPAND_IGNORE_SIZE
	stretch_mode=STRETCH_KEEP_ASPECT_CENTERED
	position=rect.position
	size=rect.size
	stage=SubViewport.new()
	stage.name="ItemStage"
	stage.transparent_bg=true
	stage.world_3d=World3D.new()
	stage.size=Vector2i(384,384)
	stage.render_target_update_mode=SubViewport.UPDATE_ONCE
	stage.gui_disable_input=true
	stage.msaa_3d=Viewport.MSAA_2X
	add_child(stage)
	texture=stage.get_texture()
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("13191e")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("bfcbd1")
	env.environment.ambient_light_energy=.72
	stage.add_child(env)
	var key:=DirectionalLight3D.new()
	key.light_color=Color("ffe1b8")
	key.light_energy=1.65
	key.rotation_degrees=Vector3(-48,-31,0)
	stage.add_child(key)
	var rim:=DirectionalLight3D.new()
	rim.light_color=Color("91b9de")
	rim.light_energy=.85
	rim.rotation_degrees=Vector3(-26,142,0)
	stage.add_child(rim)
	var eye:=Camera3D.new()
	stage.add_child(eye)
	eye.position=Vector3(1.25,.86,3.25)
	eye.look_at(Vector3(0,.08,0))
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.size=2.53
	eye.make_current()
	var base:=Node3D.new()
	stage.add_child(base)
	disk(.88,.94,.14,Vector3(0,-.91,0),paint("252b32",.44,.23),base)
	disk(.83,.83,.025,Vector3(0,-.827,0),paint("43484a",.57,.15),base)
	ring(.85,.825,Vector3(0,-.82,0),paint("a68a5a",.35,.68),base)
	object=Node3D.new()
	stage.add_child(object)
func select(value:String):
	if kind==value:return
	kind=value
	for node in object.get_children(): node.free()
	var paper:=paint("cfba90",.85)
	var ink:=paint("454e50",.87)
	var brass:=paint("b29a66",.33,.75)
	var black:=paint("424343",.56)
	match kind:
		"bread":
			box(Vector3(.93,1.22,.28),Vector3(0,-.12,0),paint("b59261",.92),object)
			box(Vector3(.91,.12,.32),Vector3(0,.53,0),paper,object,Vector3(.22,0,-.04))
			for i in 5: box(Vector3(.018,1.02,.026),Vector3(-.37+i*.042,-.14,.14),paint("8e7251",.94),object,Vector3(0,0,.016*i))
			box(Vector3(.51,.26,.015),Vector3(.08,-.07,.15),paper,object)
			for i in 3: box(Vector3(.28-.045*i,.016,.004),Vector3(.08,-.015-i*.045,.162),ink,object)
		"cup":
			disk(.43,.3,1.15,Vector3(0,-.08,0),paint("ac9c86",.48),object)
			disk(.435,.362,.32,Vector3(0,-.21,0),paint("665447",.91),object)
			ring(.447,.358,Vector3(0,.50,0),paint("d6c6a9",.44),object)
			disk(.36,.36,.025,Vector3(0,.45,0),paint("4c4239",.87),object)
		"chain":
			for i in 24:
				var f:=float(i)/24.*TAU
				ring(.12,.083,Vector3(sin(f)*.47,cos(f)*.58,.028*sin(2.*f)),brass,object,Vector3(PI*.5+(PI*.47 if i%2 else 0.),0,f))
			ring(.17,.125,Vector3(0,-.7,.04),brass,object,Vector3(PI*.5,0,0))
		"sail":
			box(Vector3(1.2,1.16,.035),Vector3.ZERO,paint("708a8c",.93),object,Vector3(0,0,-.08))
			for i in 6: box(Vector3(.015,.93,.008),Vector3(-.45+i*.18,0,.025),paint("a1aaa1",.9),object)
			box(Vector3(1.04,.023,.008),Vector3(0,-.41,.037),paper,object)
			box(Vector3(.027,1.0,.01),Vector3(-.06,.01,.038),paper,object,Vector3(0,0,-.68))
			box(Vector3(.027,.9,.01),Vector3(.26,.01,.038),paper,object,Vector3(0,0,.29))
		_:
			# Letter, print and voice-log records: paper archival visual, not a
			# claimed unique antique mesh, new evidence, photo or item.
			box(Vector3(.99,1.26,.045),Vector3(0,-.02,0),paper,object,Vector3(0,0,-.07))
			box(Vector3(.91,1.21,.024),Vector3(.035,0,.041),paint("edd8ad",.91),object,Vector3(0,0,.04))
			for i in 9:
				box(Vector3(.59-(i%3)*.12,.012,.003),Vector3(-.08,.32-i*.082,.057),ink,object)
			if kind=="signal":
				for i in 14: box(Vector3(.023,.035+.10*absf(sin(i*1.65)),.007),Vector3((i-6.5)*.045,-.24,.064),brass,object)
			else:
				disk(.112,.112,.012,Vector3(.23,-.34,.066),paint("985b47",.66),object,Vector3(PI*.5,0,0))
	object.rotation=Vector3(turn.y,turn.x,0)
	stage.render_target_update_mode=SubViewport.UPDATE_ONCE
func rotate_by(delta:Vector2):
	turn.x=wrapf(turn.x+delta.x*.012,-PI,PI)
	turn.y=clampf(turn.y+delta.y*.012,-.65,.65)
	object.rotation=Vector3(turn.y,turn.x,0)
	stage.render_target_update_mode=SubViewport.UPDATE_ONCE
