extends MeshInstance3D
## A depth-tested layer at the existing street elevation. Only 2 triangles
## cover the 23 m radius. The shader cuts out the canal and all dry areas.
# Two raised hardstand slabs and two garden walks sit above the street.
# Build one static batch per district and enable only the nearer one.
var decks: Array[MultiMeshInstance3D] = []
var last := Vector2i(-999, -999)

func _init():
	name = "RainFilm"
	var patch := PlaneMesh.new()
	patch.size = Vector2(48,48)
	patch.center_offset.y = -.0885
	mesh = patch
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://native/xinhai_surfaces/film.gdshader")
	material_override = wet
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	for area in 2:
		var deck := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var unit := PlaneMesh.new()
		unit.size = Vector2.ONE
		mm.mesh = unit
		mm.instance_count = 2
		for side in 2:
			var slab: Vector4 = [Vector4(-22,39,26.8,-.0655),Vector4(29,30,23,-.0655),
				Vector4(-19.8,34,20.8,-.063),Vector4(26,27,20.8,-.063)][area*2+side]
			mm.set_instance_transform(side,Transform3D(Basis.from_scale(Vector3(slab.y,1,slab.z)),Vector3(slab.x,slab.w,0)))
		deck.multimesh = mm
		deck.top_level = true
		deck.position = Vector3(12000,0,-300 if area==0 else 300)
		deck.material_override = wet
		deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(deck)
		decks.append(deck)

func follow(eye: Vector3, raining: bool):
	var show_film := raining and eye.y > -.087 and eye.y < 23.
	if visible != show_film:
		visible = show_film
	if show_film:
		var next := Vector2i(roundi(eye.x),roundi(eye.z))
		if last != next:
			last = next
			global_position = Vector3(last.x,0,last.y)
			for deck in decks:
				deck.visible = absf(eye.x-12000.)<68. and absf(eye.z-deck.position.z)<38.
