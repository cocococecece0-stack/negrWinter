extends Node3D
## Each resident sector is an immutable set of GPU records, never a subtree.
## The 25 simulation tiles own all physics. The exchange district also keeps
## its existing 56-cell transit/roof-service ring, then uses the same shells.
const Plan = preload("res://native/horizon/parcel.gd")
const Profiles = preload("res://native/horizon/roofs.gd")
const Dominants = preload("res://native/horizon/dominants.gd")
const MOBILE := [760.,970.,710.,346.]
const DESKTOP := [1120.,1350.,840.,418.]
# 3..23 are secondary elevations (0..6 times three cuts). The existing
# Orders stream has exactly one primary frontage per eligible parcel.
const WING := 3
const WALL := 32
const LAND := 33
const CANAL := 34
const CARGO := 35
const RELAY := 40
const HIGH := 48
const EDGE := 64
const RETURN := 76
const FIN := 88
const MOUNT := 92
const FOLDED := 96
const CREST := 128
const ATTIC := 138
const BANK := 132
const BAY := 152
const Orders=preload("res://native/world/streets/orders.gd")
const Bays = preload("res://native/urban_art/bays.gd")
const Bund = preload("res://native/urban_art/bund.gd")
const Downtown = preload("res://native/urban_art/downtown.gd")
const Sections = preload("res://native/urban_art/sections.gd")
const Streets = preload("streets.gd")

class Sector:
	var address: Vector2i
	var origin: Vector3
	var area: int
	var boxes := {} # batch -> PackedFloat32Array
	var lots: Array[Plan.Lot]
	var anchors := PackedVector3Array()
	var simple := false
	var order_lod:=2
	var cluster: WeakRef
	var relay: Node3D
	var low_relay := false
	var geometry: Array[Node3D] = []

	func put(slot: int, pose: Transform3D, tint := Color.WHITE):
		var basis := pose.basis
		var p := pose.origin
		if not boxes.has(slot): boxes[slot] = PackedFloat32Array()
		var stream: PackedFloat32Array = boxes[slot]
		stream.append_array(PackedFloat32Array([
			basis.x.x,basis.y.x,basis.z.x,p.x, basis.x.y,basis.y.y,basis.z.y,p.y,
			basis.x.z,basis.y.z,basis.z.z,p.z]))
		if slot==WALL or slot==CARGO:
			stream.append_array(PackedFloat32Array([tint.r,tint.g,tint.b,tint.a]))
		boxes[slot] = stream

	func box(slot: int, at: Vector3, dim: Vector3, tint: Color):
		put(slot,Transform3D(Basis.from_scale(dim),at),tint)

	func make(key: Vector2i, tile: Node3D):
		address = key
		origin = Vector3(key.x*100.,0,key.y*100.)
		area = Plan.district(key)
		if tile: lots = tile.get_meta("parcels")
		else: lots = Plan.survey(key)
		if area<8 and address==Plan.CENTERS[area]:
			put(RELAY+area,Transform3D(Basis.IDENTITY,origin))
		if area==9 and key.y==0:
			for side: float in [-1.,1.]:
				put(LAND,Transform3D(Basis.from_scale(Vector3(100,1,40)),origin+Vector3(0,-.09,30*side)))
			put(CANAL,Transform3D(Basis.from_scale(Vector3(100,.1,20)),origin-Vector3.UP*.7))
		else:
			put(LAND,Transform3D(Basis.from_scale(Vector3(100,1,100)),origin-Vector3.UP*.091))
		for r in lots:
			var p := r.position()
			if r.kind==Plan.Use.CARGO:
				for n in 4:
					box(CARGO,p+Vector3(n*4-6,1.45,0),Vector3(3,3,12),Color("985342") if n%2 else r.tone)
				continue
			if not r.built(): continue
			var size := r.extent
			anchors.append(p+Vector3.UP*size.y*.72)
			box(WALL,p+Vector3.UP*(size.y*.5-.09),size,r.finish)
			var detail:=Orders.target(r)
			if detail: put(Orders.START+3*detail[0],detail[1])
			var profile:=Bays.bay(key,r.id.z,r.kind,p,size)
			if profile: put(BAY+profile[0],profile[1])
			if area<8:
				var wing:=preload("res://native/world/streets/returns.gd").fit(r,detail)
				if wing: put(WING+3*(wing[0]-17),wing[1])
				_winter(r,p,size)
			elif area==8: _exchange(r,p,size)
			else: _bund(r,p,size)
			if area<9:
				# Keep new returns off historic entrances and M10's authored elevations.
				if area==0 and key.x==0 and key.y in [0,1]: continue
				var channel := area if area<8 else 8+Plan.zone(key)
				var base := 6.3 if area==8 else 3.15
				if size.y-base<2.: continue
				var axes := Basis.from_scale(Vector3(size.x*.05,(size.y-base)*.1,size.z*.05))*r.bearing
				if r.seed&16: axes = axes*Basis(Vector3.UP,PI)
				var order := (RETURN if r.frontage==1 else EDGE)+channel
				if r.frontage>=2:
					order = FOLDED+channel*2+r.frontage-2
				put(order,Transform3D(axes,p+Vector3.UP*(base-.09)))

	func _winter(r: Plan.Lot, p: Vector3, size: Vector3):
		var y := size.y+.16
		var scale := .87+.046*((r.seed>>2)%7)
		var axes := Basis.from_scale(Vector3(size.x*.05,scale,size.z*.05))*r.bearing
		if area==1:
			var variant := posmod(address.x+3*address.y+int(r.base.x>0)+2*int(r.base.z<0),4)
			if variant==3:
				put(ATTIC+area,Transform3D(axes,p+Vector3.UP*y))
				return
			axes = axes.scaled(Vector3(1.,(3.1+variant*.6)/(3.84*scale),1.))
		elif area==5:
			var top := Vector3(size.x*.67,8.,size.z*.72)
			box(WALL,p+Vector3.UP*(size.y+4.),top,r.finish)
			axes = axes.scaled(Vector3(.67,1.,.72))
			y += 7.84
		if area!=1 and r.seed&4: axes = axes*Basis(Vector3.UP,PI)
		if area==5:
			put(MOUNT+Streets.head(r.seed),Transform3D(axes,p+Vector3.UP*(y+2.71*scale)))
		put(HIGH+area,Transform3D(axes,p+Vector3.UP*y))
		if area!=1 and r.frontage==3 and not (area==0 and address.x==0 and address.y in [0,1]):
			put(ATTIC+area,Transform3D(axes,p+Vector3.UP*y))

	func _exchange(r: Plan.Lot, p: Vector3, size: Vector3):
		var zone := Plan.zone(address)
		if address==Plan.Business.ANCHORS[zone] and r.id.z==2: return # persistent Summit
		# Sun baffles, chimney stacks and fins are tied to the first terrace.
		# Occupy alternate street corners, never a rooftop access landing.
		if r.seed%5<2:
			var basis := Basis.from_scale(Vector3(size.x*.05,1.,size.z*.05))*r.bearing
			put(FIN+zone,Transform3D(basis,p+Vector3.UP*(size.y+3.06)))
		for tier in (r.style+1):
			var k := .82-.145*tier
			var shift := Vector3(signf(r.base.x)*.55*tier,size.y+3.15*tier+1.485,signf(r.base.z)*.46*tier)
			box(WALL,p+shift,Vector3(size.x*k,3.15,size.z*k),r.tone)
			if tier==r.style and r.frontage in [0,3]:
				var cap := Basis.from_scale(Vector3(size.x*k*.05,.68+.09*(r.seed%4),size.z*k*.05))
				put(CREST+zone,Transform3D(cap,p+shift+Vector3.UP*1.572))

	func _bund(r: Plan.Lot, p: Vector3, size: Vector3):
		var region := Bund.zone(address.y)
		var cornice:=preload("res://native/world/streets/canal.gd").terraces(r,address)
		if cornice: put(WING+3*(cornice[0]-17),cornice[1])
		# This corner retains its authored folded clerestory. The other
		# 34 cells accept a parapet on the outer edge of the main plate.
		if address!=Plan.CENTERS[9]:
			var orientation := r.bearing
			if r.frontage&2: orientation = orientation*Basis(Vector3.UP,PI)
			put(BANK+region*2+r.frontage%2,Transform3D(orientation,p+Vector3.UP*(size.y-.09)))
		if r.frontage!=0:
			var depth := Basis.from_scale(Vector3(1.,(size.y-12.6)*.1,1.))
			put(FOLDED+24+region,Transform3D(depth*r.bearing,p+Vector3.UP*12.51))
		for t in Plan.Canal.PLANS[r.style]:
			var h := float(t[4])*3.15
			box(WALL,p+Vector3(t[0],size.y-.09+t[3]*3.15+h*.5,0),Vector3(t[1],h,t[2]),r.finish.lightened(.07))
		var spine := p+Vector3(signf(r.base.x)*13.65,size.y*.5,-4. if r.style%2 else 4.)
		box(WALL,spine,Vector3(1.3,size.y,2.8+r.style%3),r.finish.darkened(.28))

	# The close roof batch and the cut-down section never share a render
	# frame. Hysteresis is keyed to the cell, not to the camera heading.
	func switch_roof(tile: Node3D, eye: Vector3, pc: bool):
		if area>=8: return
		if not tile:
			simple = true
			low_relay = true
			relay = null
			cluster = null
			geometry.clear()
			return
		var fresh: bool = cluster==null or cluster.get_ref()!=tile
		if fresh:
			cluster = weakref(tile)
			geometry.clear()
			relay = null
			if area==1 or address==Plan.CENTERS[area]:
				for child in tile.get_children():
					if child.has_meta("station_gable"): geometry.append(child)
					if child.has_meta("district_relay"):
						relay = child
						child.visibility_range_end = 0.
			if tile.has_node("Rooflines"):
				geometry.append(tile.get_node("Rooflines").get_child(0))
			for roof in geometry: roof.visibility_range_end = 0.
		if relay:
			var fallback := eye.distance_to(origin)>(192. if low_relay else 214.)
			if fresh or fallback!=low_relay:
				low_relay = fallback
				relay.visible = not fallback
		var threshold := (218. if pc else 178.) if area!=1 else 144.
		var low := eye.distance_to(origin)>threshold+(-9. if simple else 9.)
		if fresh or low!=simple:
			for roof in geometry: roof.visible = not low
			simple = low

# Workers own detached records only. No SceneTree, GPU or live parcel
# references cross this boundary. Keep the queue intact until promotion.
class SurveyPage:
	var keys: Array[Vector2i]
	var sectors: Array[Sector] = []
	var generation: int
	var task: int

	func build():
		for i in range(keys.size()-1,-1,-1):
			var sector := Sector.new()
			sector.make(keys[i],null)
			sectors.append(sector)

var page: SurveyPage
var generation := 0
var pages_committed := 0

func _retire_page(wait: bool):
	if not page: return
	if not wait and not WorkerThreadPool.is_task_completed(page.task): return
	WorkerThreadPool.wait_for_task_completion(page.task)
	if generation==page.generation and not wait:
		var start := Time.get_ticks_usec()
		for sector in page.sectors:
			var key: Vector2i = pending.pop_back()
			assert(key==sector.address)
			residents[key] = sector
		serviced += page.sectors.size()
		pages_committed += 1
		dirty = true
		build_peak_us = maxi(build_peak_us,Time.get_ticks_usec()-start)
	page = null

func _dispatch():
	if page or pending.is_empty(): return
	var count := mini(pending.size(),32 if pc else 20)
	page = SurveyPage.new()
	page.generation = generation
	page.keys = pending.slice(pending.size()-count)
	page.task = WorkerThreadPool.add_task(page.build,false,"Morozov skyline")

var long_view=preload("long_view.gd").new()
var city
var family := -1
var radius := 0.
var pc := false
var center := Vector2i(-999,-999)
var residents := {}
var pending: Array[Vector2i] = []
var batches := {}
var skin: ShaderMaterial
var members := {}
var previous := Transform3D.IDENTITY
var lens := Projection.IDENTITY
var dirty := true
var visible_cells := 0
var visible_lots := 0
var furthest := 0.
var build_peak_us := 0
var upload_count := 0
var serviced := 0
var initialized := false

func setup(manager):
	name = "Horizon"
	city = manager
	pc = not city.Visual.mobile() and RenderingServer.get_current_rendering_method()=="forward_plus"
	process_priority = 92
	city.add_child(self)

static func clip(f: int, desktop: bool) -> float:
	return DESKTOP[f] if desktop else MOBILE[f]

func _unload():
	long_view.clear()
	for batch in batches.values(): batch.free()
	batches.clear()
	skin = null
	members.clear()
	residents.clear()
	pending.clear()
	initialized = false
	visible_cells = 0
	visible_lots = 0
	furthest = 0.
	build_peak_us = 0
	upload_count = 0
	serviced = 0

func _exit_tree():
	_retire_page(true)
	long_view.clear(true)
	city = null

func _valid(key: Vector2i) -> bool:
	match family:
		0: return key.x>=-30 and key.x<=50 and key.y>=-20 and key.y<=60
		1: return key.x>=70 and key.x<=90 and absi(key.y)<=10
		2: return absi(key.x-120)<=2 and absi(key.y)<=3
	return false

func move(next: Vector2i,force:=false):
	if next==center and not force: return
	generation += 1
	var new_family := maxi(0,Plan.district(next)-7)
	var jump := new_family!=family or next.distance_squared_to(center)>32
	if new_family!=family: _unload()
	family = new_family
	center = next
	radius = clip(family,pc)*float(preload("res://native/interface/options.gd").values.range)*.01
	city.scene.player.camera.far = radius
	dirty = true
	if family==0 and center.length_squared()<25: long_view.prefetch()
	if family==3: return # The connected court shells follow the story graph.
	var limit := ceili((radius+105.)*.01)
	var reach := (radius+142.)*(radius+142.)
	for key: Vector2i in residents.keys():
		if 10000.*key.distance_squared_to(center)>reach: residents.erase(key)
	pending.clear()
	# Outside in for pop_back. A new row in the walking case has already
	# been surveyed, so no new collision or scene work on a ring swap.
	for ring in range(limit,-1,-1):
		for x in range(-ring,ring+1):
			for y in range(-ring,ring+1):
				if maxi(absi(x),absi(y))!=ring: continue
				var key := center+Vector2i(x,y)
				if 10000.*(x*x+y*y)>reach or not _valid(key): continue
				if residents.has(key): continue
				pending.append(key)
	# The 25 hot sectors reuse their existing survey. Only per-instance data
	# are built here. Distant addresses are spread over later frames.
	if jump: _build(25,0)
	if family==0: _dispatch()

func _build(budget: int, usecs: int):
	# Explicit synchronous drains and immediate jumps supersede an old page.
	if page: generation += 1
	var started := Time.get_ticks_usec()
	var count := 0
	while count<budget and not pending.is_empty():
		var key: Vector2i = pending.pop_back()
		var cell := Sector.new()
		cell.make(key,city.tiles.get(key))
		residents[key] = cell
		count += 1
		if usecs>0 and Time.get_ticks_usec()-started>=usecs: break
	if count:
		build_peak_us = maxi(build_peak_us,Time.get_ticks_usec()-started)
		serviced += count
		dirty = true

func _process(_delta):
	if family<0 or family==3 or not is_instance_valid(city): return
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	if family==1 and not city.chapter or family==2 and not city.line: return
	var closed: bool = (family==1 and city.chapter.skyline.sealed) or (family==2 and city.line.view.interior)
	if visible==closed: visible = not closed
	if closed:
		long_view.restore()
		return
	long_view.sync(self,cam)
	var view := cam.get_camera_transform()
	var projection := cam.get_camera_projection()
	_retire_page(false)
	if family==0: _dispatch()
	elif not pending.is_empty(): _build(32 if pc else 24,2500)
	if not dirty and lens==projection and previous.origin.distance_squared_to(view.origin)<1. \
			and previous.basis.z.dot(view.basis.z)>.99992 and previous.basis.x.dot(view.basis.x)>.99992:
		return
	previous = view
	lens = projection
	_select(cam,view.origin)
	dirty = false
	initialized = true

func _select(cam: Camera3D, eye: Vector3):
	var planes := cam.get_frustum()
	var forward := -cam.global_basis.z
	var chosen := {}
	var range_sq := (radius+76.)*(radius+76.)
	visible_cells = 0
	visible_lots = 0
	furthest = 0.
	for key: Vector2i in residents:
		var cell: Sector = residents[key]
		var tile = city.tiles.get(key)
		if tile or cell.cluster or not cell.low_relay: cell.switch_roof(tile,eye,pc)
		var d2 := Vector2(eye.x-cell.origin.x,eye.z-cell.origin.z).length_squared()
		if d2>range_sq: continue
		var h := 83. if cell.area==8 else 65. if cell.area==9 else 45.
		if Plan.Business.outside(planes,cell.origin+Vector3.UP*h,Vector3(66.,h+19.,66.)): continue
		var offset := (center-key).abs()
		var outer: bool = not tile and (family!=1 or maxi(offset.x,offset.y)>4)
		if outer:
			visible_cells += 1
			visible_lots += cell.anchors.size()
			for anchor in cell.anchors:
				var depth := forward.dot(anchor-eye)
				if depth>furthest and depth<radius and not Plan.Business.outside(planes,anchor,Vector3.ZERO):
					furthest = depth
		var near_m:=175. if pc else 120.
		var mid_m:=395. if pc else 289.
		# Test the edge of the parcel as well as its centre. A diagonal
		# walk can be 70 m closer to the visible corner. Only count air
		# above the roof envelope, so flying beside a tower keeps its ribs.
		var delta:=Vector2(eye.x-cell.origin.x,eye.z-cell.origin.z).abs()
		var altitude:=maxf(eye.y-cell.origin.y-2.*h,0.)
		var nearest:=(delta-Vector2(50.,50.)).max(Vector2.ZERO).length_squared()+altitude*altitude
		var span:=d2+altitude*altitude
		var tight:=cell.order_lod==0
		var hold:=nearest<pow((86. if pc else 60.)+(6. if tight else -6.),2.)
		cell.order_lod=0 if hold or span<pow(near_m+(10. if tight else -10.),2.) else (
			1 if span<pow(mid_m+(14. if cell.order_lod<2 else -14.),2.) else 2)
		for slot in cell.boxes:
			var group:int=slot
			if slot>=Orders.START or slot<WALL:
				group+=cell.order_lod
			elif group>=CREST or (group>=FIN and group<FOLDED):
				pass # keep the profile through the 5x5 and 9x9 handoffs
			elif group>=EDGE:
				if d2>(430.*430. if pc else 338.*338.): continue
			elif group>=HIGH:
				if not cell.simple: continue
			elif group>=RELAY:
				if not cell.low_relay: continue
			elif not outer: continue
			if not chosen.has(group): chosen[group] = []
			chosen[group].append(key)
	for group in members:
		if not chosen.has(group): batches[group].multimesh.visible_instance_count = 0
	for group in chosen:
		if members.get(group)==chosen[group]: continue
		if not batches.has(group): _create(group)
		var mm: MultiMesh = batches[group].multimesh
		var records := PackedFloat32Array()
		var slot:int=group-group%3 if group>=Orders.START or group<WALL else group
		for key in chosen[group]: records.append_array(residents[key].boxes[slot])
		var stride := 16 if mm.use_colors else 12
		var count := records.size()/stride
		if count>mm.instance_count: mm.instance_count = nearest_po2(count)
		records.resize(mm.instance_count*stride)
		mm.buffer = records
		mm.visible_instance_count = count
		upload_count += 1
	members = chosen

func _create(group: int):
	var draw := MultiMeshInstance3D.new()
	draw.name = "Sector%d"%group
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = group in [WALL,CARGO]
	if group<WALL: mm.mesh=Orders.mesh(group-WING+3*17)
	elif group>=Orders.START: mm.mesh=Orders.mesh(group-Orders.START)
	elif group>=BAY: mm.mesh = Bays.mesh(group-BAY)
	elif group>=ATTIC: mm.mesh = Sections.attic(group-ATTIC)
	elif group>=BANK: mm.mesh = Bund.cap((group-BANK)/2,group%2==1)
	elif group>=CREST: mm.mesh = Downtown.crest(group-CREST)
	elif group>=FOLDED+24: mm.mesh = Bund.ribs(group-FOLDED-24)
	elif group>=FOLDED+16: mm.mesh = Downtown.elevation((group-FOLDED-16)/2,group%2==1)
	elif group>=FOLDED: mm.mesh = Sections.winter((group-FOLDED)/2,group%2==1)
	elif group>=MOUNT: mm.mesh = Streets.mount(group-MOUNT)
	elif group>=FIN: mm.mesh = Dominants.parapet(group-FIN)
	elif group>=RETURN: mm.mesh = Streets.order(group-RETURN)
	elif group>=EDGE: mm.mesh = Profiles.elevation(group-EDGE)
	elif group>=HIGH: mm.mesh = Profiles.crown(group-HIGH)
	elif group>=RELAY: mm.mesh = Dominants.relay(group-RELAY)
	elif group==LAND:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		mm.mesh = plane
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://native/horizon/roads.gdshader")
		mat.set_shader_parameter("region",9 if family==2 else family)
		mat.set_shader_parameter("paving",city.basic.get_shader_parameter("asphalt"))
		draw.material_override = mat
	else:
		mm.mesh = city.cube
		if group==CANAL: draw.material_override = city.canal.water
		elif group==CARGO: draw.material_override = preload("res://native/architecture_trim.tres")
		elif family==1: draw.material_override = city.chapter.skyline.distance_material
		elif family==2: draw.material_override = city.canal.roofs.blocks.distance_mat
		else: draw.material_override = city.tower_material
	if group>=FOLDED or group<WALL:
		if skin==null:
			skin = ShaderMaterial.new()
			skin.shader = preload("res://native/urban_art/skin.gdshader")
			var district: String = ["morozov","aurelia","xinhai"][family]
			preload("res://native/architecture_identity/batches.gd").bind_plates(skin,district)
		draw.material_override = skin
	draw.multimesh = mm
	batches[group] = draw
	add_child(draw)

func report() -> Dictionary:
	return {"family":family,"resident":residents.size(),"pending":pending.size(),
		"outer":visible_cells,"shells":visible_lots,"far_anchor_m":snappedf(furthest,.1),
		"peak_build_us":build_peak_us,"uploads":upload_count,"worker_pages":pages_committed}
