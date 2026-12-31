extends RefCounted
## The same seeded footprint feeds both the walkable tile and the skyline.
const Kit = preload("res://native/architecture_mesh.gd")
const Geo = preload("res://native/country/geo.gd")
const INK := Color("253441")
const COPPER := Color("b1613e")
const BRONZE := Color("bd9259")
const GREEN := Color("488577")
const ALLOY := Color("a6bdc6")
const WARM := Color("ffcf82")
const LIME := Color("cfc2aa")
const TONES := [Color("598498"),Color("ad8060"),Color("53766c"),Color("746e89")]
const ANCHORS := [Vector2i(80,0),Vector2i(84,0),Vector2i(80,4),Vector2i(84,4)]
const FLOORS := [39,17,16,34]
var meshes := {}
var horizon := MultiMeshInstance3D.new()
var distance_material := ShaderMaterial.new()
var cells := {}
var mask := -1
var last_view := Transform3D.IDENTITY
var last_projection := Projection.IDENTITY
var sealed := false
var plants := {}
var batches := preload("res://native/aurelia_art/batching.gd").new()
var kit := preload("res://native/aurelia_art/plant.gd").new()
var exterior: Array[MeshInstance3D] = []
var streets
var last := Vector2i(-999,-999)

static func lot(key: Vector2i, area: int, sx: int, sz: int, rng: RandomNumberGenerator) -> Vector4:
	var tint := rng.randf_range(0,.22)
	var floors := rng.randi_range([13,6,5,11][area],[34,15,13,25][area])
	var w := rng.randf_range(18,25)
	var d := rng.randf_range(17,24)
	if key==ANCHORS[area] and sx==1 and sz==-1:
		floors = FLOORS[area]
	elif posmod(key.x*7+key.y*3+sx*5+sz,9)==0:
		floors += [8,2,3,10][area]
	return Vector4(w,d,3.15*floors,tint)

static func style(key: Vector2i, sx: int, sz: int) -> int:
	return posmod(key.x*5+key.y*3+int(sx>0)+2*int(sz>0),4)

func setup(chapter):
	kit.setup(chapter.city.Visual.mobile())
	batches.setup(chapter,kit)
	streets = chapter.art.streets
	streets.setup(chapter)
	horizon.name = "DistantBlocks"
	horizon.multimesh = MultiMesh.new()
	horizon.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	horizon.multimesh.use_colors = true
	horizon.multimesh.mesh = _distant_lod(chapter.city.cube)
	horizon.multimesh.instance_count = 56*21
	horizon.multimesh.visible_instance_count = 0
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	distance_material.shader = preload("res://native/aurelia_distance.gdshader")
	horizon.material_override = distance_material
	chapter.add_child(horizon)
	# The four silhouettes stay continuous when a detailed tile is exchanged
	# for its impostor. The frustum culls them independently from the ring.
	for area in 4:
		var key: Vector2i = ANCHORS[area]
		var peak := Kit.place(chapter,_landmark(area),"Summit%d"%area,0.)
		exterior.append(peak)
		peak.position = Vector3((key.x-80)*100.+29.,FLOORS[area]*3.15-.09,key.y*100.-29.)

# Every distant box rests on solid ground or on a wider tier. Share the
# original cube's positions/normals but omit the buried underside in this LOD.
static func _distant_lod(cube: BoxMesh) -> ArrayMesh:
	var data := cube.get_mesh_arrays()
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var keep := PackedInt32Array()
	for index in data[Mesh.ARRAY_INDEX]:
		if normals[index].y > -.5: keep.append(index)
	data[Mesh.ARRAY_INDEX] = keep
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func _proxy(key: Vector2i) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8831 + key.x*997 + key.y*7919
	var origin := Vector3((key.x-80)*100.,0,key.y*100.)
	var area := int(key.x>=82)+2*int(key.y>=2)
	var out := [[origin-Vector3.UP*.25,Vector3(100,.25,100),INK]]
	for sx in [-1,1]:
		for sz in [-1,1]:
			var dims := lot(key,area,sx,sz,rng)
			if area==2 and sx==sz: continue
			var p := origin+Vector3(sx*29.,0,sz*29.)
			var tint: Color = TONES[area].lightened(dims.w)
			out.append([p+Vector3.UP*(dims.z*.5-.09),Vector3(dims.x,dims.z,dims.y),tint])
			var count := 1+style(key,sx,sz)
			if key==ANCHORS[area] and sx==1 and sz==-1: continue
			for i in count:
				var k := .82-.145*i
				var at := p+Vector3(sx*.55*i,dims.z+3.15*i+1.485,sz*.46*i)
				out.append([at,Vector3(dims.x*k,3.15,dims.y*k),tint])
				if i==count-1:
					out.back().append(i%2)
	return out

# Planes point out of the frustum. Test the innermost support point, never
# just a tile centre, to keep edge and near-plane intersections intact.
static func outside(planes: Array[Plane], center: Vector3, half: Vector3) -> bool:
	for plane in planes:
		if plane.distance_to(center)>plane.normal.abs().dot(half)+.05: return true
	return false

func stream(center: Vector2i):
	if last==center and mask!=-1: return
	last = center
	mask = -1
	var keep := {}
	for x in range(-4,5):
		for z in range(-4,5):
			if maxi(absi(x),absi(z))<=2: continue
			var key := center+Vector2i(x,z)
			# Use the same metric chart margin as the live tile builder.
			# Otherwise a view at the west quay creates opaque towers on the
			# surveyed sea, where no lot exists. This is only a visual LOD.
			var at:=Vector2(key)*100.+Geo.xz(Geo.SHIFT[1])
			if Geo.margin(at,1)>0.: continue
			keep[key] = cells[key] if cells.has(key) else _proxy(key)
	cells = keep
	if cells.is_empty() and horizon.multimesh: horizon.multimesh.visible_instance_count=0
	for i in range(exterior.size()-1,-1,-1):
		if not is_instance_valid(exterior[i]) or exterior[i].get_parent().is_queued_for_deletion():
			exterior.remove_at(i)
	for plant in plants.keys():
		if not is_instance_valid(plant) or plant.get_parent().is_queued_for_deletion():
			plants.erase(plant)

func update_view(camera: Camera3D, tiles: Dictionary):
	if not camera or cells.is_empty(): return
	var view := camera.get_camera_transform()
	var projection := camera.get_camera_projection()
	if mask!=-1 and last_view==view and last_projection==projection: return
	var moved := last_view.origin!=view.origin or last_projection!=projection or mask==-1
	last_view = view
	last_projection = projection
	var planes := camera.get_frustum()
	var eye := view.origin
	var tile = tiles.get(Vector2i(roundi(eye.x*.01),roundi(eye.z*.01)))
	var blocked := false
	if tile and tile.has_meta("openings"):
		for box: AABB in tile.get_meta("openings"):
			if not box.has_point(eye): continue
			# The entire front, including the glass, is a potential opening.
			var half := Vector3(box.size.x*.5+1.,2.6,.4)
			var front := Vector3(box.get_center().x,2.4,box.position.z-.35)
			blocked = outside(planes,front,half)
	# Project each plant's bounds onto its own opaque roof. From above,
	# or for an orthographic view, leave the normal mesh LOD in charge.
	if moved or sealed!=blocked:
		for plant in plants:
			var cone: AABB = plants[plant]
			var offset := eye-cone.position
			var hidden := (camera.projection==Camera3D.PROJECTION_PERSPECTIVE and offset.y<0.
				and absf(offset.x) < -offset.y*cone.size.x and absf(offset.z) < -offset.y*cone.size.z)
			var show := not (blocked or hidden)
			if plant.visible!=show: plant.visible = show
	streets.update(tiles,planes,eye,outside)
	if sealed!=blocked or mask==-1:
		sealed = blocked
		horizon.visible = not sealed
		for node in exterior: node.visible = not sealed
	if not sealed: _update_ring(planes)
	batches.update(planes,eye,plants,outside,blocked)

func _update_ring(planes: Array[Plane]):
	# A 56-bit mask keeps one draw and avoids uploads while panning within
	# the same visible set. Bounds cover the tallest tier and the ground.
	var next := 0
	var bit := 1
	for key: Vector2i in cells:
		var center := Vector3(key.x*100.,75.,key.y*100.)
		if not outside(planes,center,Vector3(50.,76.,50.)): next |= bit
		bit <<= 1
	if mask==next: return
	mask = next
	var mm := horizon.multimesh
	var count := 0
	var units := [[],[]]
	bit = 1
	for key in cells:
		if mask & bit:
			for item: Array in cells[key]:
				mm.set_instance_transform(count,Transform3D(Basis.from_scale(item[1]),item[0]))
				mm.set_instance_color(count,item[2])
				if item.size()==4:
					var model: int = item[3]
					var at := Transform3D(Basis.IDENTITY,item[0]+Vector3.UP*1.575)
					units[model].append(at)
				count += 1
		bit <<= 1
	mm.visible_instance_count = count
	batches.ring = units

func dress(body, key: Vector2i, p: Vector3, area: int, dims: Vector4, road: Array, buildings: Array):
	mask = -1
	var sx := signi(int(p.x))
	var sz := signi(int(p.z))
	var variant := style(key,sx,sz)
	var top := p+Vector3.UP*(dims.z-.09)
	var landmark: bool = key==ANCHORS[area] and sx==1 and sz==-1
	if not landmark:
		# Stagger service floors away from the street-facing edge.
		var count := 1+variant
		for i in count:
			var k := .82-.145*i
			var size := Vector3(dims.x*k,3.15,dims.y*k)
			var shift := Vector3(sx*.55*i,3.15*i,sz*.46*i)
			buildings.append([top+shift+Vector3.UP*1.575,size,TONES[area]])
			if i==count-1 or area==0:
				road.append([top+shift+Vector3.UP*3.15,size*Vector3(1.03,.07,1.03),BRONZE if area<2 else ALLOY,3])
		var shift := Vector3(sx*.55*(count-1),count*3.15,sz*.46*(count-1))
		var plant := kit.add_to(body,top+shift,variant,(key.x+key.y+area)%4)
		var extent: Vector3 = plant.get_meta("extent")+shift.abs()*Vector3(1,0,1)
		var clearance := Vector3(dims.x*.5,0,dims.y*.5)-Vector3(extent.x+.1,0,extent.z+.1)
		plants[plant] = AABB(body.position+top,clearance/(3.15*count+extent.y))
	# Keep the existing detailed podium and run the pilasters to the actual roof.
	var h := dims.z-12.6
	for j in [-1,1]:
		var tint := BRONZE if area==0 else (COPPER if area==1 else ALLOY)
		var span := .62 if area<2 else .32
		road.append([p+Vector3(j*dims.x*.48,12.51+h*.5,-sz*dims.y*.5),Vector3(span,h,.62),tint,3])
		road.append([p+Vector3(-sx*dims.x*.5,12.51+h*.5,j*dims.y*.46),Vector3(.52,h,span),tint,3])
	var floors := roundi(dims.z/3.15)
	var id := 10+area*4+variant+floors*16
	if not meshes.has(id): meshes[id] = _front(area,variant,floors)
	var node := Kit.place(body,meshes[id],"UpperFront",132.)
	exterior.append(node)
	var orient := (0 if sx<0 else 3) if sz<0 else (1 if sx<0 else 2)
	node.transform = Transform3D(Basis.from_scale(Vector3(dims.x*.05,1.,dims.y*.05))*Basis(Vector3.UP,orient*PI*.5),p-Vector3.UP*.09)
	preload("res://native/architecture_identity/uptown.gd").dress(body,node.transform,area,variant,dims.z,landmark,self)

	if area==2: body.get_parent().chapter.street.gardens.balcony(node.transform,variant)

func _front(area: int, variant: int, floors: int) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .13
	preload("res://native/aurelia_art/envelope.gd").apply(m,area,variant,floors)
	for face in 2:
		var b := Basis(Vector3.UP,face*PI*.5)
		m.pose = Transform3D(b,b.z*10.)
		var tint: Color = [LIME,COPPER,GREEN,ALLOY][area]
		if area==1 and face==variant%2:
			for row in 4:
				var y := 6.3+row*3.15
				m.box(Vector3(0,y,.98),Vector3(5.9,.13,1.57),INK,Kit.METAL)
				m.beam(Vector3(-2.5,y+1.,1.7),Vector3(2.5,y+1.,1.7),.085,.085,INK)
				var sign_x := 1. if row%2 else -1.
				if row<3:
					for z in [.85,1.52]:
						m.beam(Vector3(-1.9*sign_x,y,z),Vector3(1.9*sign_x,y+3.15,z),.13,.17,INK)
					m.fine_detail = true
					for j in 12:
						m.box(Vector3(sign_x*(j/12.-.5)*3.8,y+3.15*j/12.,1.18),Vector3(.33,.07,.82),INK,Kit.METAL)
					m.fine_detail = false
				for k in 11: m.jamb(Vector3(k*.5-2.5,y+.5,1.7),Vector3(.055,1.,.055),INK,Kit.METAL)
		elif area==2:
			# Stepped planters on the garden facades, with alternating gaps.
			for k in 3:
				var x := (k-1)*5.65
				var y := 9.94+3.15*((k+variant+face)%2)
				m.box(Vector3(x,y,.71),Vector3(4.53,.44,1.28),ALLOY,Kit.METAL)
				m.box(Vector3(x,y+.216,.71),Vector3(4.45,.035,1.16),Color("544537"),Kit.STONE)
		elif area==3:
			# Each brace terminates on a shoe anchored back into the spandrel.
			for j in 4:
				var start := Vector3(-10+j*5.,6.3,.72)
				var end := start+Vector3(5.,9.3,0.)
				if variant%2: start.y = 15.6; end.y = 6.3
				m.beam(start,end,.26,.32,tint)
				for pin in [start,end]:
					m.box(pin-Vector3.BACK*.36,Vector3(.46,.39,.97),INK,Kit.METAL)
		else:
			for j in 5:
				m.jamb(Vector3(j*5.-10.,14.1,.24),Vector3(.57,3.,.62),tint)
		m.fine_detail = true
		for j in 6:
			m.box(Vector3((j-2.5)*3.333,9.75,.34),Vector3(2.83,.12,.74),tint,Kit.METAL)
		m.fine_detail = false
	return m.bake()

func _landmark(area: int) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .24
	match area:
		0: # Ribbed limestone lantern with a tapering radio mast.
			for j in 4:
				var size := 17.-3.*j
				m.box(Vector3.UP*(j*6.+3.),Vector3(size,6.,size),INK,Kit.GLASS)
				for side in [-1,1]:
					for k in 5:
						var x := (k-2)*size*.2
						m.box(Vector3(x,j*6.+3.,side*size*.5),Vector3(.46,7.,.6),LIME)
						m.box(Vector3(side*size*.5,j*6.+3.,x),Vector3(.6,7.,.46),LIME)
				m.box(Vector3.UP*(j*6.+6.),Vector3(size+.6,.3,size+.6),WARM,Kit.LIGHT)
			m.taper(Vector3.UP*24.,10.,4.,.6,BRONZE,Kit.METAL)
			m.taper(Vector3.UP*34.,16.,.55,.07,WARM,Kit.LIGHT)
			for i in 4:
				var side := Basis(Vector3.UP,i*PI*.5).z
				m.beam(side*4.41+Vector3.UP*24.,side*.49+Vector3.UP*36.,.19,.22,LIME)
			for h in [33.86,37.3,41.9]:
				m.taper(Vector3.UP*h,.26,.95,.79,BRONZE,Kit.METAL)
		1: # Copper clock tower
			m.box(Vector3.UP*5.,Vector3(12,10,12),COPPER,Kit.OXIDE)
			m.taper(Vector3.UP*10.,6.,9.,.02,GREEN,Kit.OXIDE,8)
			m.taper(Vector3.UP*15.23,1.53,1.12,.54,BRONZE,Kit.METAL)
			m.taper(Vector3.UP*16.76,4.28,.32,.062,GREEN,Kit.OXIDE)
			for face in 4:
				var b := Basis(Vector3.UP,face*PI*.5)
				m.pose = Transform3D(b,b.z*6.1+Vector3.UP*5.6)
				# Patinated dial and bronze bezel behind the twelve markers.
				for k in 24:
					var a := k*TAU/24.
					var u := Vector3(sin(a),cos(a),0)
					var v := Vector3(sin(a+TAU/24.),cos(a+TAU/24.),0)
					var back := Vector3.FORWARD*.062
					m.face(back+u*.2,back+v*.2,back+v*3.51,back+u*3.51,GREEN,Kit.OXIDE)
					m.face(u*3.51,v*3.51,v*3.83,u*3.83,BRONZE,Kit.METAL)
				for k in 12:
					var a := k*PI/6.
					m.box(Vector3(3.*sin(a),3.*cos(a),0),Vector3(.35,.84,.23),WARM,Kit.LIGHT,Basis(Vector3.BACK,-a))
				m.beam(Vector3.ZERO,Vector3(-1.35,1.1,0),.24,.26,INK)
				m.beam(Vector3.ZERO,Vector3(-1.68,-1.91,0),.21,.28,INK)
		2: # Barrel-vaulted winter conservatory
			m.box(Vector3(0,10.1,0),Vector3(1.13,.42,14.63),BRONZE,Kit.METAL)
			for j in [-1.,1.]:
				m.beam(Vector3(0,10.21,7.26*j),Vector3(0,12.43,7.26*j),.145,.145,BRONZE)
				m.taper(Vector3(0,12.19,7.26*j),.85,.41,.02,GREEN,Kit.OXIDE)
			for k in 12:
				var a := k*PI/12.
				var b := a+PI/12.
				var u := Vector3(8.*cos(a),10.*sin(a),0)
				var v := Vector3(8.*cos(b),10.*sin(b),0)
				m.face(u+Vector3.FORWARD*7.,v+Vector3.FORWARD*7.,v+Vector3.BACK*7.,u+Vector3.BACK*7.,GREEN,Kit.GLASS)
				for z in [-7.,-3.5,0.,3.5,7.]:
					m.beam(u+Vector3.BACK*z,v+Vector3.BACK*z,.28,.36,BRONZE)
				for end in [-7.,7.]:
					m.beam(Vector3(u.x,0,end),Vector3(u.x,maxf(.1,u.y),end),.14,.16,GREEN)
		3: # Twin facets with a suspended observation room
			for side in [-1,1]:
				var height: float = 26.+4.*side
				m.box(Vector3(5.6*side,height*.5,0),Vector3(4.7,height,13.),Color("507a99"),Kit.GLASS)
				for z in [-6.55,6.55]:
					m.beam(Vector3(side*3.3,0,z),Vector3(side*7.95,height,z),.31,.32,ALLOY)
					m.box(Vector3(side*7.96,height*.5,z),Vector3(.16,height,.16),Color("8ce2ff"),Kit.LIGHT)
			for z in [-3.59,3.59]:
				m.beam(Vector3(3.64,28.2,z),Vector3(-2.29,18.56,z),.154,.14,ALLOY)
				m.box(Vector3(0,18.49,z),Vector3(16.21,.19,.26),INK,Kit.METAL)
			m.box(Vector3.UP*17.,Vector3(16.,3.,7.),ALLOY,Kit.GLASS)
			m.box(Vector3.UP*15.5,Vector3(16.4,.35,7.5),BRONZE,Kit.METAL)
	return m.bake()
