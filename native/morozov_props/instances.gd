extends RefCounted
## One close and one distant submission for the entire live grid, per prop type.
## Positions are in the same space as the city root. The manager owns lifetime.
const Kit = preload("res://native/morozov_props/kit.gd")
var poses: Array[Transform3D] = []
var colours: Array[Color] = []
var batches: Array[MultiMeshInstance3D] = []
var offset: Vector3
var radius: float
var split: float
var limit: float
var shadow: MultiMeshInstance3D
var shadow_centre: Vector3
var shadow_range: float

func _init(parent: Node3D, model: String, district: int, library: int, threshold: float, end := 0.):
	split = threshold
	limit = end
	for far in [false,true]:
		var batch := Kit.batch(parent,model,district,far,library)
		batches.append(batch)
	var bounds := batches[0].multimesh.mesh.get_aabb().merge(batches[1].multimesh.mesh.get_aabb())
	offset = bounds.get_center()
	radius = bounds.size.length()*.5

# Large equipment gets a cheap shadow-only volume. Keep casters behind
# the camera when their shadows can still reach the visible foreground.
func shadow_box(size: Vector3, centre: Vector3, reach: float):
	var proxy := BoxMesh.new()
	proxy.size = size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = proxy
	shadow = MultiMeshInstance3D.new()
	shadow.name = str(batches[0].name)+"Shadow"
	shadow.multimesh = mm
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	batches[0].get_parent().add_child(shadow)
	shadow_centre = centre
	shadow_range = reach

func clear():
	poses.clear()
	colours.clear()

func release():
	for batch in batches: batch.queue_free()
	batches.clear()
	if shadow: shadow.queue_free()

func draw(planes: Array[Plane], eye: Vector3):
	var shadows := []
	var tiers := [[],[]]
	var paint := [[],[]]
	for i in poses.size():
		var pose := poses[i]
		var point := pose*offset
		var dist := eye.distance_to(point)
		if limit>0. and dist>limit: continue
		if shadow and dist<shadow_range:
			shadows.append(pose.translated_local(shadow_centre))
		# Include the entire model and a guard band for small camera motions.
		var visible := true
		for plane in planes:
			if plane.distance_to(point)>radius+1.+.06*dist:
				visible = false
				break
		if visible:
			var tier := int(dist>split)
			tiers[tier].append(pose)
			if not colours.is_empty(): paint[tier].append(colours[i])
	if shadow: Kit.fill(shadow,shadows)
	for i in 2:
		Kit.fill(batches[i],tiers[i])
		for j in paint[i].size():
			batches[i].multimesh.set_instance_custom_data(j,paint[i][j])
