extends "res://native/xinhai_joinery.gd"
## Fittings for the central 100 m only. Local +X follows a railing.
const Craft = preload("res://native/xinhai_craft.gd")
const BRONZE := Color("ae7948")
const IRON := Color("253a39")
const STONE_GREY := Color("acaa9b")
const CELADON := Color("3c6960")
const GLOW := Color("ffcb81")

static func planting_sites() -> Array[Vector3]:
	var sites: Array[Vector3] = []
	for x: float in [-41.,-17.4,-12.,15.,36.,43.]:
		for bank: float in [-1.,1.]:
			if bank>0. and x< -12.: continue
			sites.append(Vector3(x,-.09,bank*19.35))
	return sites

static func plant(city, body):
	var tables: Array[Transform3D] = []
	var trees: Array[Transform3D] = []
	# Leave clear the terrace stairs, both berths, the path at 16 m
	# and the entire 8 m approach to the gates.
	for x in [-33.,-29.7,-26.4,18.,32.]:
		var at := Vector3(x,-.09,-20.3)
		tables.append(Transform3D(Basis(Vector3.UP,x*.37),at))
		city._solid(body,at+Vector3.UP*.47,Vector3(1.94,.94,1.94))
	for at in planting_sites():
		var basis := Basis(Vector3.UP,at.x*1.91).scaled(Vector3.ONE*(.49+.12*sin(at.x*signf(at.z))))
		trees.append(Transform3D(basis,at))
		city._solid(body,at+Vector3.UP*1.24,Vector3(.42,2.48,.42))
	# Two unshadowed fittings under the arcade, faded well before HLOD.
	for x in [-32.45,-19.55]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x,3.23,-23.17)
		lamp.light_color = Color("ffbe82")
		lamp.light_energy = 1.56
		lamp.omni_range = 6.35
		lamp.omni_attenuation = 1.63
		lamp.shadow_enabled = false
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 24.
		lamp.distance_fade_length = 9.
		lamp.visible = false
		body.add_child(lamp)
		if not body.has_meta("market_lamps"): body.set_meta("market_lamps",[])
		body.get_meta("market_lamps").append(lamp)
	# Immutable source transforms and bounds. Cull whole cafe sets so
	# chairs and tables always change visibility together.
	var bounds: Array[AABB] = []
	var batches := []
	for area in [1,2]:
		var transforms := tables if area==1 else trees
		var path := "res://assets/streetscape/outdoor_table_chair_set_01/outdoor_table_chair_set_01.gltf" if area==1 else "res://assets/environment/broadleaf_0_far.glb"
		var source := load(path).instantiate() as Node3D
		var parts := source.find_children("*","MeshInstance3D",true,false)
		if source is MeshInstance3D: parts.append(source)
		for part in parts:
			var group := MultiMesh.new()
			group.transform_format = MultiMesh.TRANSFORM_3D
			group.mesh = part.mesh
			if area==2:
				group.mesh = part.mesh.duplicate()
				preload("res://native/aurelia_venue.gd")._tree_materials(group.mesh)
			group.instance_count = transforms.size()
			var local: Transform3D = part.transform
			var ancestor = part.get_parent()
			while ancestor and ancestor!=source:
				local = ancestor.transform*local
				ancestor = ancestor.get_parent()
			var poses: Array[Transform3D] = []
			var full := AABB()
			for j in transforms.size():
				var placement := transforms[j]*local
				group.set_instance_transform(j,placement)
				if area==1:
					poses.append(placement)
					var box := placement*group.mesh.get_aabb()
					full = box if j==0 else full.merge(box)
					if j==bounds.size(): bounds.append(box)
					else: bounds[j] = bounds[j].merge(box)
			if area==1:
				# Keep PR41's bounds for LOD and the distance cutoff.
				group.custom_aabb = full
				batches.append([group,poses])
			var item := MultiMeshInstance3D.new()
			item.multimesh = group
			item.name = "QuayCafe" if area==1 else "QuayCanopy"
			item.visibility_range_end = 47. if area==1 else 96.
			item.visibility_range_end_margin = 4.
			if area==1: item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(item)
		source.free()
	body.set_meta("cafe_bounds",bounds)
	body.set_meta("cafe_batches",batches)
	body.set_meta("cafe_mask",(1<<bounds.size())-1)

func edgework() -> ArrayMesh:
	lod_error = .039
	for at in planting_sites():
		# Flush iron grates with radial slots and a dark open tree pit.
		for j in 16:
			var a := Vector3(cos(j*TAU/16.),0,sin(j*TAU/16.))
			var b := Vector3(cos((j+1)*TAU/16.),0,sin((j+1)*TAU/16.))
			var foot := at+Vector3.UP*.017
			face(foot,foot+b*.74,foot+a*.74,foot+a*.74,IRON,METAL)
			indices.resize(indices.size()-3)
			distant.resize(distant.size()-3)
			fine_detail = true
			strip(foot+a*.24+Vector3.UP*.008,foot+a*.72+Vector3.UP*.008,.029,Vector3.UP,BRONZE)
			fine_detail = false
	for side: float in [-1.,1.]:
		for bank: float in [-1.,1.]:
			var foot := Vector3(side*4.,-.09,bank*18.)
			Craft.lathe(self,foot,[Vector2(0,.39),Vector2(.16,.39),Vector2(.37,.305),Vector2(.49,.362),Vector2(.62,.28)],STONE_GREY,STONE,12)
			taper(foot+Vector3.UP*.61,4.67,.28,.235,Color("923d2c"),ASH,16)
			for y in [.64,4.28,4.51]:
				taper(foot+Vector3.UP*y,.109,.305,.32,BRONZE,INLAY,12)
			for s in [-1.,1.]:
				beam(foot+Vector3(0,3.96,0),foot+Vector3(0,5.22,s*1.34),.16,.19,IRON)
	return bake()

# Shared local batches. Split at an existing post, never generate that post twice.
func rail(count: int, terminal: bool) -> ArrayMesh:
	lod_error = .039

	for h in [.21,.81,1.02]:
		box(Vector3(0,h,0),Vector3(count*2.,.052,.078),IRON,METAL)
	box(Vector3(0,1.067,0),Vector3(count*2.,.055,.113),BRONZE,ASH)
	for i in count+int(terminal):
		var p := Vector3(i*2.-count,0,0)
		taper(p,1.066,.067,.054,IRON,METAL,8)
		taper(p,.167,.13,.084,BRONZE,METAL,8)
		if i==count: continue
		# The underside is buried in the quay or bridge slab.
		var a := p+Vector3(.006,.038,.211)
		var b := a+Vector3.RIGHT*1.988
		var c := b+Vector3.FORWARD*.422
		var d := a+Vector3.FORWARD*.422
		var down := Vector3.DOWN*.168
		face(a,b,c,d,STONE_GREY,STONE)
		face(a+down,b+down,b,a,STONE_GREY,STONE)
		face(c+down,d+down,d,c,STONE_GREY,STONE)
		fine_detail = true
		face(b+down,c+down,c,b,STONE_GREY,STONE)
		face(d+down,a+down,a,d,STONE_GREY,STONE)
		fine_detail = false
		# A pierced diamond between paired pickets. Fine stiles drop first.
		var hub := p+Vector3(1,.51,0)
		for s in [-1.,1.]:
			for t in [-1.,1.]:
				# Both end cuts meet the next picket or a crossbar.
				var start := indices.size()
				beam(hub+Vector3(.43*s,0,0),hub+Vector3(0,.3*t,0),.034,.043,BRONZE)
				indices.resize(start+24)
			fine_detail = true
			_stile(hub+Vector3(.45*s,0,0),.039)
			for dx in [.62,.79]:
				_stile(hub+Vector3(dx*s,0,0),.028)
			fine_detail = false

	return bake()

func lights() -> ArrayMesh:
	lod_error = .039
	for i in 4: _lamp(Vector3(10.+11.*i,-.99,0))
	return bake()

func _stile(p: Vector3, width: float):
	# Two folded faces on each side. Rail crossbars hide both end cuts.
	var v := Vector3.UP*.31
	for side in [-1.,1.]:
		var a := p+Vector3(width*side*.67,0,0)
		var b := p+Vector3(0,0,width*side*.67)
		var c := p-Vector3(width*side*.67,0,0)
		face(c-v,b-v,b+v,c+v,IRON,METAL)
		face(b-v,a-v,a+v,b+v,IRON,METAL)

func _lamp(p: Vector3):
	taper(p,1.24,.233,.202,IRON,METAL,8)
	Craft.lathe(self,p,[Vector2(1.23,.235),Vector2(1.34,.25),Vector2(1.45,.148),Vector2(2.18,.103),Vector2(2.26,.254)],CELADON,METAL)
	taper(p+Vector3.UP*2.26,.55,.207,.255,GLOW,LIGHT,8)
	for i in 4:
		var a := Vector3(cos(i*PI*.5),0,sin(i*PI*.5))
		beam(p+a*.2+Vector3.UP*2.22,p+a*.248+Vector3.UP*2.82,.038,.041,BRONZE)
	Craft.lathe(self,p,[Vector2(2.8,.342),Vector2(2.86,.347),Vector2(2.97,.126),Vector2(3.1,.031),Vector2(3.13,.001)],IRON,METAL)

func launch() -> ArrayMesh:
	lod_error = .055
	# Loft the deck to the same superellipse as the cabin's flared hull.
	var center := Vector3(0,-.098,0)
	for j in 24:
		var a := _rim(j)
		var b := _rim(j+1)
		var drop := Vector3.DOWN*.097
		face(center,b,a,a,Color("99643e"),ASH)
		face(b,a,a+drop,b+drop,BRONZE,METAL)
	for s: float in [-1.,1.]:
		pose = Transform3D(Basis(Vector3.UP,s*PI*.5),Vector3(1.83*s,0,0))
		for x in [-1.6,1.6]:
			taper(Vector3(x,-.09,0),2.84,.079,.056,BRONZE,METAL,10)
			beam(Vector3(x,2.08,0),Vector3(x*.66,2.77,0),.075,.07,IRON)
		for j in 6:
			var p := Vector3((j-2.5)*.51,.32,-.26)
			box(p,Vector3(.47,.76,.53),CELADON,ASH)
			box(p+Vector3(0,.01,-.273),Vector3(.36,.53,.028),BRONZE,INLAY)
		for h in [1.36,2.49]:
			box(Vector3(0,h,0),Vector3(3.32,.064,.107),IRON,METAL)
		for k in 12:
			var x := (k-5.5)*.27
			box(Vector3(x,2.68,.01),Vector3(.185,.32,.064),BRONZE,ASH)
	pose = Transform3D.IDENTITY
	return bake()

func _rim(i: int) -> Vector3:
	var angle := TAU*i/24.
	var x := signf(cos(angle))*pow(absf(cos(angle)),.51)
	var z := signf(sin(angle))*pow(absf(sin(angle)),.51)
	return Vector3(x*2.046,-.098,z*2.31)
