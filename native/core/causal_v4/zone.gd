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
			# Plate lands inside the existing plinth envelope. Torn seam,
			# hanging pins and scattered flecks stay after airborne chips sleep.
			k.box(Vector3(x,.224,.025),Vector3(.36,.315,.041),color.darkened(.34),wood,b)
			for j in 5:
				var dx:=sin(19.*j+7.*i)*.149
				var chip:=Vector3(x+dx,.192,.128*cos(37.*j+i))
				k.taper(chip,.016+.004*j,.026,.014,LIGHT if j%2 else color,wood,5)
			for t in [-1.,1.]:
				k.beam(Vector3(x+.156*t,1.32,0),Vector3(x+.165*t,1.27-.064*(i%2),.035*t),.03,.023,METAL,Kit.OXIDE)
				k.beam(Vector3(x+.161*t,.35,0),Vector3(x+.127*t,.48,.041*t),.038,.028,color,wood)
			continue
		k.box(Vector3(x,.912,0),Vector3(.409,.78,.08),color,wood)
		for side in [-1.,1.]:
			var z:float=side*.047
			if n>0 and i==n:
				var seam:=Vector3(x-.193,.91,z)
				for j in 4:
					var tip:=seam+Vector3(.042-.006*j,.032 if j%2 else -.067,0)
					k.beam(seam,tip,.016-.003*j,.012,Color("2c241f"),Kit.OXIDE)
					seam=tip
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
	match region:
		"XINHAI":
			for i in 5:
				k.beam(Vector3(-.62+i*.26,1.385,0),Vector3(-.49+i*.26,1.505,0),.043,.17,LIGHT,Kit.ASH)
				k.beam(Vector3(-.49+i*.26,1.505,0),Vector3(-.36+i*.26,1.385,0),.043,.17,color,Kit.ASH)
		"AURELIA":
			k.box(Vector3(0,1.403,0),Vector3(1.42,.031,.144),LIGHT,Kit.LIGHT)
		"NOCTIS","ATLAS":
			var last:=Vector3(.118,1.49,0)
			for i in range(1,13):
				var next:=Vector3(.118*cos(i*PI/6.),1.49+.118*sin(i*PI/6.),0)
				k.beam(last,next,.024,.064,color)
				last=next
		"CORRIDORS":
			for side in [-1.,1.]:
				for h in [.58,.92,1.26]:
					k.box(Vector3(.71*side,h,0),Vector3(.122,.098,.13),LIGHT,Kit.PAINT)
	if fitting:
		for x in [-.82,.82]:
			k.taper(Vector3(x,0,0),1.59,.034,.031,METAL,Kit.METAL,6)
			for height in [.41,.94,1.39]: k.taper(Vector3(x,height,0),.069,.056,.056,LIGHT,Kit.METAL,6)
		k.box(Vector3(0,1.58,0),Vector3(1.78,.052,.35),Color("8d7152"),Kit.ASH)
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

# The adapter is attached once to the local CausalWorld. The owner emits
# committed only after its journal write succeeds. Re-streaming a projection
# and EchoInspect never spawn an impact, or create a save entry.
static func bind_impacts(core):
	if not core or not core.has_signal("committed") or core.has_node("ImpactSleeve"): return
	var pool:=Impacts.new()
	pool.name="ImpactSleeve"
	core.add_child(pool)
	core.committed.connect(pool.event)
	core.region_changed.connect(pool.clear)
	core.rewind_started.connect(pool.clear)
	if core.world: core.world.slot_loaded.connect(pool.clear)

func _ready():
	bind_impacts(get_parent())

class Impacts extends MultiMeshInstance3D:
	const COUNT:=6
	var bursts:=0
	var target:=""
	var key:=""
	var centres:=PackedVector3Array()
	var velocities:=PackedVector3Array()
	var spin:=PackedFloat32Array()
	var floor_y:=0.
	var time:=0.
	var haze:CPUParticles3D

	func _ready():
		set_physics_process(false)
		hide()

	func _setup():
		var shard:=Kit.new()
		shard.taper(Vector3(0,-.012,0),.026,.051,.026,Color("aa9071"),Kit.STONE,5)
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=shard.bake()
		batch.instance_count=COUNT
		multimesh=batch
		cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		haze=CPUParticles3D.new()
		haze.emitting=false
		haze.one_shot=true
		haze.amount=8
		haze.lifetime=.51
		haze.explosiveness=.83
		haze.direction=Vector3.UP
		haze.spread=72.
		haze.gravity=Vector3(0,-.52,0)
		haze.initial_velocity_min=.24
		haze.initial_velocity_max=.85
		haze.color_ramp=Gradient.new()
		haze.color_ramp.colors=PackedColorArray([Color(.52,.44,.34,.23),Color(.52,.44,.34,0.)])
		var dust:=SphereMesh.new()
		dust.radius=.086
		dust.height=.145
		dust.radial_segments=6
		dust.rings=3
		var m:=StandardMaterial3D.new()
		m.vertex_color_use_as_albedo=true
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		dust.material=m
		haze.mesh=dust
		haze.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(haze)

	func clear(_transaction:Variant=null):
		hide()
		set_physics_process(false)
		target=""
		key=""
		if haze: haze.emitting=false

	func event(row:Dictionary):
		if row.kind!="impact" or row.event_id==key: return
		var core=get_parent()
		if not core.has_zone(row.target_ref): return
		var node:MeshInstance3D=core.visual_for(row.target_ref)
		if not node.mesh or not node.is_visible_in_tree(): return
		var box:=node.get_aabb()
		var origin:=box.get_center()
		if core.live.has(row.target_ref):
			origin=Vector3((clampi(core.get_projection("impact",row.target_ref).get("value",1),1,3)-2)*.425,.91,0.)
		else:
			origin.y=clampf(1.05,box.position.y,box.end.y)
			var nearest:Vector3=node.to_local(core.to_global(core.eye())).clamp(box.position,box.end)
			origin=origin.lerp(nearest,.81)
		if not multimesh: _setup()
		global_position=node.to_global(origin)
		floor_y=node.to_global(box.position).y-global_position.y+.025
		target=row.target_ref
		key=row.event_id
		time=0.
		bursts+=1
		var rng:=RandomNumberGenerator.new()
		rng.seed=key.hash()
		centres.resize(COUNT)
		velocities.resize(COUNT)
		spin.resize(COUNT)
		for i in COUNT:
			centres[i]=Vector3.ZERO
			velocities[i]=Vector3(rng.randf_range(-.86,.86),rng.randf_range(.48,1.45),rng.randf_range(-.86,.86))
			spin[i]=rng.randf_range(5.,13.)
			multimesh.set_instance_transform(i,Transform3D.IDENTITY)
		show()
		haze.restart()
		set_physics_process(true)

	func _physics_process(dt:float):
		var core=get_parent()
		if time>1.24 or not core.has_zone(target) or core.get_projection("impact",target).is_empty():
			clear()
			return
		time+=dt
		for i in COUNT:
			var v:=velocities[i]
			var next:=centres[i]+v*dt-Vector3.UP*4.9*dt*dt
			v.y-=9.8*dt
			if next.y<floor_y:
				next.y=floor_y
				v=Vector3(v.x*.41,-v.y*.19 if v.y<-.72 else 0.,v.z*.41)
				spin[i]*=.44
			velocities[i]=v
			centres[i]=next
			var rotation:=Basis(Vector3.UP,i*1.76)*Basis(Vector3.RIGHT,spin[i]*time)
			var size:=maxf(.001,1.-smoothstep(.81,1.23,time))
			multimesh.set_instance_transform(i,Transform3D(rotation.scaled(Vector3(1.,.61,.47)*size),next))
