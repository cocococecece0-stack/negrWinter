extends Node3D
## All table positions are metre contacts, local +Z faces the viewer.
## Each cell owns one pair of batches per solid profile. Profiles share
## their GLB, packed plates and one shop-lettering texture.
const Source = preload("res://native/architecture_identity/batches.gd")
const ROOT := "res://assets/props/world_detail_v4/"
const TOWNS := ["morozov","aurelia","xinhai","noctis"]
var model := {}
var batches := {}
var skin := ShaderMaterial.new()
var board := StandardMaterial3D.new()
var glass := StandardMaterial3D.new()
var signs := SurfaceTool.new()
var panes := SurfaceTool.new()
var has_sign := false
var has_glass := false
var slots := 0
var pc := false
var signal_poses: Array[Transform3D] = []

func configure(id: String, chart: int, groups: Array):
	name = id
	pc = RenderingServer.get_current_rendering_method()=="forward_plus" and not OS.get_cmdline_user_args().has("--touch")
	skin.shader = preload("res://native/architecture_identity/order.gdshader")
	Source.bind_plates(skin,TOWNS[chart])
	if ResourceLoader.exists(ROOT+"letters.png"): board.albedo_texture = load(ROOT+"letters.png")
	board.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	board.roughness = .6
	board.emission_enabled = true
	board.emission_texture = board.albedo_texture
	board.emission = Color("ffcd8f")
	board.emission_energy_multiplier = .075
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(.17,.285,.327,.135)
	glass.roughness = .106
	signs.begin(Mesh.PRIMITIVE_TRIANGLES)
	panes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for group in groups:
		var path: String=ROOT+"v4_"+group+".glb"
		if not ResourceLoader.exists(path): continue
		var packed:=ResourceLoader.load(path) as PackedScene
		if not packed: continue
		var library:=packed.instantiate()
		for child in library.find_children("*","MeshInstance3D",true,false):
			model[String(child.name)] = child.mesh
		library.free()

static func pose(p: Vector3, yaw := 0., scale_by := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw).scaled_local(scale_by),p)

func put(part: String, at: Transform3D, reach := 114., close := 28.):
	if not model.has(part) or not model.has(part+"Far"): return
	assert(at.basis.determinant()>0.)
	var cell := Vector2i(floori(at.origin.x/42.),floori(at.origin.z/42.))
	var key := [cell,part,roundi(reach),roundi(close)]
	if not batches.has(key): batches[key]=[]
	batches[key].append(at)
	slots += 1

func _quad(target: SurfaceTool, frame: Transform3D, w: float, h: float, index: int):
	for i in [0,1,2,0,2,3]:
		var uv: Vector2 = [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN][i]
		target.set_normal(frame.basis.z.normalized())
		target.set_uv((Vector2(index%4,index/4)+Vector2.ONE*.026+uv*.948)*.25)
		target.add_vertex(frame*Vector3((uv.x-.5)*w,(.5-uv.y)*h,0.))

func plaque(index: int, at: Transform3D, w: float, h: float):
	if not board.albedo_texture: return
	has_sign = true
	_quad(signs,at,w,h,index)

func shop(part: String, at: Transform3D, poster: int, glazed:=false):
	if not model.has(part): return
	put(part,at,89.,34.)
	if glazed:
		var bulb:=OmniLight3D.new()
		bulb.position=at*Vector3(0,2.14,.91)
		bulb.omni_range=2.06
		bulb.light_color=Color("ffce9f")
		bulb.light_energy=.68
		bulb.distance_fade_enabled=true
		bulb.distance_fade_begin=14.
		bulb.distance_fade_length=7.
		add_child(bulb)
	else:
		has_glass = true
		_quad(panes,at.translated_local(Vector3(0,1.77,2.033)),3.06,1.69,0)
	plaque(poster,at.translated_local(Vector3(0,2.473,2.112)),1.31,.376)

func _surface(tool: SurfaceTool, mat: Material, end: float):
	var n := MeshInstance3D.new()
	n.mesh=tool.commit()
	n.material_override=mat
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end=end
	add_child(n)

func flush():
	for key in batches:
		var poses: Array = batches[key]
		var cut: float = key[3]*(1.52 if pc else 1.)
		for low in [false,true]:
			var mm := MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=model[key[1]+("Far" if low else "")]
			mm.instance_count=poses.size()
			for j in poses.size(): mm.set_instance_transform(j,poses[j])
			var node := MultiMeshInstance3D.new()
			node.name=String(key[1])+("_Shell" if low else "_Detail")
			node.multimesh=mm
			node.material_override=skin
			node.visibility_range_begin=cut if low else 0.
			node.visibility_range_end=key[2]*(1.21 if pc else 1.) if low else cut
			if low or not pc: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
	if has_sign: _surface(signs,board,76.)
	if has_glass: _surface(panes,glass,33.)
	batches.clear()
	model.clear()
