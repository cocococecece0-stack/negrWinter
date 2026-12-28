extends "res://native/architecture_mesh.gd"
## Noctis masonry in local wall coordinates. Front faces point along +Z.
const Surface = preload("res://assets/noctis/finish.gd")
const ROOF := 11
const BASALT := Color("38364d")
const SLATE := Color("515572")
const ASHLAR := Color("837b91")
const BONE := Color("ada0a3")
const BRONZE := Color("bb8649")
const BRASS := Color("e4b86f")
const IRON := Color("302837")
const AMBER := Color("cf7832")
const PANES := [Color("ce813e"),Color("579bab"),Color("ae5c83")]

func _init():
	lod_error = .105

func bake(shadow_only := false) -> ArrayMesh:
	var mesh := super.bake(shadow_only)
	if not shadow_only: mesh.surface_set_material(0,Surface.material())
	return mesh

func panel(p: Vector3, w: float, h: float, tint: Color, kind := STONE):
	var x := Vector3.RIGHT*w*.5
	var y := Vector3.UP*h*.5
	face(p-x-y,p+x-y,p+x+y,p-x+y,tint,kind)

func radial(angle: float) -> Vector3:
	return Vector3(cos(angle),sin(angle),0)

# A ring can also be a broken arc on the damaged side of the rift.
func wheel(p: Vector3, r: float, width: float, tint: Color, kind := METAL, n := 16, arc := TAU, offset := 0.):
	var a := radial(offset)
	for i in n:
		var b := radial(offset+arc*(i+1)/n)
		face(p+a*(r-width),p+a*r,p+b*r,p+b*(r-width),tint,kind)
		a = b

func rose(p: Vector3, r: float, tint: Color, petals := 12):
	wheel(p,r,r*.16,ASHLAR,STONE,petals*2)
	wheel(p,r*.85,r*.64,BASALT,STONE,petals)
	for j in petals:
		var spoke := radial(j*TAU/petals)
		var wing := Vector3(-spoke.y,spoke.x,0)*r*1.75/petals
		var at := p+Vector3.BACK*.024
		var core := at+spoke*r*.54
		face(at+spoke*r*.21,core-wing,at+spoke*r*.82,core+wing,tint if j%2 else AMBER,LIGHT)
	wheel(p+Vector3.BACK*.031,r*.24,r*.19,BRASS,METAL,8)

func lancet(base: Vector3, w: float, h: float, tint: Color):
	var x := Vector3.RIGHT*w*.5
	var top := base+Vector3.UP*h
	var spring := top-Vector3.UP*w*.78
	face(base-x,base+x,spring+x,spring-x,IRON,STONE)
	face(spring-x,spring+x,top+x*.015,top-x*.015,IRON,STONE)
	var lower := base+Vector3.BACK*.023+Vector3.UP*w*.09
	for sign_x: int in [-1,1]:
		var a := lower+x*(sign_x*.45)
		var b := a+Vector3.UP*(h-w*1.07)
		face(a-x*.34,a+x*.34,b+x*.34,b-x*.34,tint,LIGHT)
		face(b-x*.34,b+x*.34,b+Vector3.UP*w*.38+x*.04,b+Vector3.UP*w*.38-x*.04,tint,LIGHT)
	var detail := fine_detail
	fine_detail = true
	for s: int in [-1,1]:
		var edge := spring+x*s
		jamb((edge+base+x*s)*.5,Vector3(w*.11,h-w*.78,.24),ASHLAR)
		beam(edge,top,w*.13,.24,BONE,STONE)
	strip(lower+Vector3.BACK*.017-x,lower+Vector3.BACK*.017+x,w*.08,Vector3.BACK,BRASS)
	for j in 2:
		var rib := lower+Vector3.UP*(h-w)*(.36+.34*j)+Vector3.BACK*.02
		strip(rib-x,rib+x,.069,Vector3.BACK,IRON)
	fine_detail = detail

func pinnacle(p: Vector3, r: float, h: float, tint := BASALT):
	taper(p,h*.11,r*.72,r,ASHLAR,STONE,6)
	taper(p+Vector3.UP*h*.11,h*.07,r,r*.92,BRONZE,METAL,6)
	taper(p+Vector3.UP*h*.18,h*.82,r*.92,.018,tint,STONE,6)

# One instanced run per spatial cluster, never one city-wide bounding box.
func repeat_on(parent: Node3D, poses: Array[Transform3D], label: String, limit: float):
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = bake()
	batch.instance_count = poses.size()
	for i in poses.size(): batch.set_instance_transform(i,poses[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = limit
	node.visibility_range_end_margin = 3.
	parent.add_child(node)

# A single far mesh controls a group of close batches. Visibility parents
# switch the entire group together with hysteresis, including in photo mode.
func cluster(body: Node3D, label: String, near: Array, start: float, end: float):
	var shell := place(body,bake(),label,end)
	shell.visibility_range_begin = start
	shell.visibility_range_begin_margin = 5.
	for detail: GeometryInstance3D in near:
		detail.visibility_parent = detail.get_path_to(shell)
