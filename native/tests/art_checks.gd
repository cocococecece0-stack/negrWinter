extends SceneTree
## Geometry/material/layout checks for the production native model and
## touch HUD. Headless assertions do not replace a renderer/device review.
class World extends "res://native/main.gd":
	func checks() -> void:
		pass

var failures: Array[String] = []

func _initialize():
	call_deferred("run")

func check(ok: bool, name: String):
	if not ok:
		failures.append(name)

func dimensions(nodes: Array) -> Vector2i:
	var vertices:=0
	var triangles:=0
	for node in nodes:
		if node.mesh:
			for i in node.mesh.get_surface_count():
				var arrays: Array=node.mesh.surface_get_arrays(i)
				vertices += arrays[Mesh.ARRAY_VERTEX].size()
				triangles += int(arrays[Mesh.ARRAY_INDEX].size()/3)
	return Vector2i(vertices,triangles)

func run():
	var g:=World.new()
	g.args=PackedStringArray(["--smoke","--touch"])
	g.mobile=true
	root.add_child(g)
	var car=g.car
	var mesh_node: MeshInstance3D=car.get_node_or_null("SculptedBody")
	check(mesh_node!=null,"licensed shell")
	check(car.get_node_or_null("DistantBody")!=null,"distant silhouette")
	check(car.leaves.size()==2 and car.leaves[-1].get_node_or_null("DoorVolume")!=null,"moving door collision")
	if mesh_node:
		var bb := mesh_node.mesh.get_aabb()
		check(bb.size.x>1.75 and bb.size.x<2.40 and bb.size.z>3.95 and bb.size.z<4.80,"real vehicle envelope")
		var sane := true
		var uv2 := 0
		for i in mesh_node.mesh.get_surface_count():
			var arr := mesh_node.mesh.surface_get_arrays(i)
			for v in arr[Mesh.ARRAY_VERTEX]: sane = sane and v.is_finite()
			if arr[Mesh.ARRAY_TEX_UV2] != null and arr[Mesh.ARRAY_TEX_UV2].size() > 0: uv2 += 1
		check(sane,"finite licensed shell vertices")
		check(uv2>=9,"material surfaces retain UV2")
	check(car.wheels.size()==4 and car.head.size()==2,"four real rotating wheels and lights")
	check(car.glass.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED and car.glass.albedo_color.a<.60,
		"separate translucent glazing")
	check(car.paint.clearcoat_enabled,"clearcoat on main body")
	check(g.hero.rig.get_bone_count()==10,"suit skeleton retained")
	check(not g.hero.frames[0].visible and not g.hero.frames[1].visible,"folded flight suit has no broad shoulder wings")
	for i in 80:g.hero.animate(.016,Vector3(15,-4,0),true,false,0)
	check(g.hero.frames[0].visible and g.hero.frames[1].visible,"both actual sails deploy")
	var touch=g.ui.touch
	for dimensions2 in [Vector2(1280,720),Vector2(1660,720),Vector2(1440,900)]:
		touch.size=dimensions2
		touch.center=Vector2(touch.inset+111,touch.size.y-touch.inset_bottom-105)
		touch.refresh()
		for b in touch.buttons:
			if b[1] in [KEY_F,KEY_R,KEY_V,KEY_SPACE,KEY_Q]:
				check(b[0].size.x>=98. and b[0].size.y>=98.,"generous hit rectangles retained")
		for i in touch.buttons.size():
			for j in range(i+1,touch.buttons.size()):
				check(not touch.buttons[i][0].intersects(touch.buttons[j][0]),"touch zones do not overlap at "+str(dimensions2))
	var courier_dim:=dimensions(g.hero.find_children("*","MeshInstance3D",true,false))
	var coupe_dim:=dimensions(g.car.find_children("*","MeshInstance3D",true,false))
	print("ACTOR ART geometry: courier vertices/triangles=",courier_dim," coupe=",coupe_dim)
	check(courier_dim.y<110000 and coupe_dim.y<160000,"bounded hero/car geometry budget")
	g.free()
	if failures.is_empty():
		print("NATIVE ART PASS")
	else:
		push_error(str(failures))
	quit(0 if failures.is_empty() else 1)
