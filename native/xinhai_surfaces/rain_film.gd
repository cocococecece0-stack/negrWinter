extends MeshInstance3D
## A depth-tested layer at the existing street elevation. Only 2 triangles
## cover the 23 m radius. The shader cuts out the canal and all dry areas.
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

func follow(eye: Vector3, raining: bool):
	var show_film := raining and eye.y > -.087 and eye.y < 23.
	if visible != show_film:
		visible = show_film
	if show_film:
		var next := Vector2i(roundi(eye.x),roundi(eye.z))
		if last != next:
			last = next
			global_position = Vector3(last.x,0,last.y)
