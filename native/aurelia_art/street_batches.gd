extends RefCounted
## Source batches stay with the streamed tile. The visible pass uses one
## MultiMesh per finish, independent of tile boundaries. No GPU readback.
const OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const DEPTH := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
var origin: Vector3
var groups := {}
var previous := {}
var flexible := {}

class Section:
	var packed := PackedFloat32Array()
	var box: AABB
	var material: Material

func group(chapter: Node3D, id, mesh: Mesh, mat: Material, shadow: bool, boxes := false, codes := false):
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.use_colors = boxes
	mm.use_custom_data = codes
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = DEPTH if shadow else OFF
	node.name = "StreetBatch%d"%groups.size()
	chapter.add_child(node)
	if id is String and id in ["painted_wooden_bench","metal_trash_can"]:
		flexible[id] = node
	groups[id] = mm
	previous[id] = []

func setup(chapter):
	origin = chapter.global_position
	var art = chapter.art
	for mat in [art.street,art.quay,art.wall]:
		group(chapter,mat,chapter.city.cube,mat,false,true,mat!=art.wall)
	var street = chapter.street
	var casts: Node = load("res://assets/aurelia_art/street_cast.glb").instantiate()
	for id in street.PROPS:
		group(chapter,id,street.meshes[id],street.finishes[id],false)
		group(chapter,id+"_depth",casts.find_child(id,true,false).mesh,null,true)
	casts.free()
	group(chapter,"bistro",street.meshes.bistro,street.finishes.bistro,false)
	group(chapter,"canopy",street.branches.mesh,null,false)
	group(chapter,"distant",street.trees.mesh,null,false)
	group(chapter,"shade",street.trees.mesh,null,true)

# Called after the station has appended its geometry, before any view culling.
func capture(node: MultiMeshInstance3D, finish, items: Array, wall: bool):
	if items.size()!=node.multimesh.instance_count: return
	var tile := node.get_parent() as Node3D
	var pieces := {}
	for item in items:
		var center: Vector3 = item[0]
		var size: Vector3 = item[1]
		var color: Color = item[2]
		# Keep roofs separate from crosswalks, and each parcel independent.
		var key := Vector3i(roundi(center.x/28.),int(center.y>9.),roundi(center.z/28.))
		var part: Section = pieces.get(key)
		var point := tile.global_position+center
		var box := AABB(point-size*.5,size)
		if not part:
			part = Section.new()
			part.box = box
			part.material = node.material_override
			pieces[key] = part
		else:
			part.box = part.box.merge(box)
		var p := point-origin
		part.packed.append_array(PackedFloat32Array([
			size.x,0,0,p.x, 0,size.y,0,p.y, 0,0,size.z,p.z,
			color.r,color.g,color.b,color.a]))
		if not wall:
			var code: int = item[3] if item.size()>3 else finish.METAL
			part.packed.append_array(PackedFloat32Array([0,1,0,1] if code==finish.LAMP else [code*.25,0,0,1]))
	var sections: Array = tile.get_meta("street_sections",[])
	sections.append_array(pieces.values())
	tile.set_meta("street_sections",sections)
	if wall:
		# An off-screen building can still shade the road.
		node.cast_shadow = DEPTH
	else:
		node.hide()

func update(tiles: Dictionary, planes: Array[Plane], eye: Vector3, outside: Callable):
	var visible := {}
	for id in groups: visible[id] = []
	for tile in tiles.values():
		if not tile.has_meta("street_sections") or not tile.is_visible_in_tree(): continue
		for part: Section in tile.get_meta("street_sections"):
			if not outside.call(planes,part.box.get_center(),part.box.size*.5):
				visible[part.material].append(part)
		var center: Vector3 = tile.global_position
		if center.distance_squared_to(eye)>184.*184.: continue
		for id in tile.get_meta("street_props"):
			var tree: bool = id=="canopy"
			for local: Transform3D in tile.get_meta("street_props")[id]:
				var t := local.translated(center-origin)
				var point := t.origin+origin
				var dist := eye.distance_squared_to(point)
				if dist>(126.*126. if tree else 115.*115.): continue
				if id=="bistro":
					if dist>64.*64.: continue
				elif dist<54.*54.:
					visible["shade" if tree else id+"_depth"].append(t)
				var bounds: AABB = t*groups[id].mesh.get_aabb()
				if outside.call(planes,origin+bounds.get_center(),bounds.size*.5+Vector3.ONE*.4): continue
				visible["distant" if tree and dist>51.*51. else id].append(t)
	for id in groups:
		var list: Array = visible[id]
		if previous[id]==list: continue
		previous[id] = list
		var mm: MultiMesh = groups[id]
		if mm.use_colors:
			var data := PackedFloat32Array()
			for part: Section in list: data.append_array(part.packed)
			var stride := 20 if mm.use_custom_data else 16
			@warning_ignore("integer_division")
			var count := data.size()/stride
			if count>mm.instance_count: mm.instance_count = ceili(count/128.)*128
			if count:
				data.resize(mm.instance_count*stride)
				mm.buffer = data
			mm.visible_instance_count = count
		else:
			if list.size()>mm.instance_count: mm.instance_count = ceili(list.size()/8.)*8
			for i in list.size(): mm.set_instance_transform(i,list[i])
			mm.visible_instance_count = list.size()
			if flexible.has(id):
				preload("res://native/environment/props.gd").bind(flexible[id],id,list)
