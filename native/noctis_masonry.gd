extends "res://native/architecture_mesh.gd"
## Noctis masonry in local wall coordinates. Front faces point along +Z.
const Surface = preload("res://assets/noctis/finish.gd")
const ROOF := 11
const BASALT := Color("363c48")
const SLATE := Color("505969")
const ASHLAR := Color("807d80")
const BONE := Color("ada0a3")
const BRONZE := Color("bb8649")
const BRASS := Color("e4b86f")
const IRON := Color("302837")
const AMBER := Color("cf7832")
const PANES := [Color("ce813e"),Color("bb693d"),Color("9d3e42")]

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

# Splayed reveals. The leading edge stands 20 cm proud of the glazing.
func rose(p: Vector3, r: float, tint: Color, petals := 12):
	var at := p+Vector3.BACK*.018
	var lip := Vector3.BACK*.2
	var saved := fine_detail
	wheel(at,r*.91,r*.90,BASALT,STONE,petals*2)
	wheel(at+lip,r,r*.121,ASHLAR,STONE,petals*2)
	for j in petals:
		var spoke := radial(j*TAU/petals)
		var wing := Vector3(-spoke.y,spoke.x,0)*r*2.08/petals
		var centre := at+Vector3.BACK*.019
		var core := centre+spoke*r*.55
		face(centre+spoke*r*.13,core-wing,centre+spoke*r*.842,core+wing,tint if j%2 else AMBER,LIGHT)
		fine_detail = true
		for k in 2:
			var a := radial((2*j+k)*PI/petals)
			var b := radial((2*j+k+1)*PI/petals)
			face(at+a*r*.81,at+a*r*.88+lip,at+b*r*.88+lip,at+b*r*.81,BONE,STONE)
			face(at+b*r,at+b*r+lip,at+a*r+lip,at+a*r,SLATE,STONE)
		if r>1.:
			strip(core-wing+lip*.27,core+wing+lip*.27,.045,Vector3.BACK,BRONZE)
			var bar := centre+lip*.5
			strip(bar+spoke*r*.14,core+wing+lip*.5,r*.034,Vector3.BACK,BONE,STONE)
			strip(core+wing+lip*.5,bar+spoke*r*.84,r*.034,Vector3.BACK,BONE,STONE)
		fine_detail = saved
	wheel(at+lip,r*.222,r*.08,BRASS,METAL,petals)
	wheel(at+lip*.62,r*.15,r*.149,tint,LIGHT,petals)

# Store a metric chart in the unused fractional part of the finish tag.
# Disjoint from integer tags and from the authored GLB UV2 path.
func _chart(points: Array[Vector2], back := 4):
	var start := finishes.size()-back
	for j in 4:
		finishes[start+j] += Vector2(.25+points[j].x/128.,points[j].y)

func _rim_point(p: Vector3, centre: float, width: float) -> Vector3:
	var normal := Vector3(absf(p.x)+centre,p.y,0).normalized()
	if absf(p.x)<.004:
		return Vector3(0.,p.y+width/maxf(.1,normal.y),0.)
	return p+Vector3(signf(p.x)*normal.x,normal.y,0)*width

func lancet(base: Vector3, w: float, h: float, tint: Color):
	var half := w*.5
	var rise := minf(h*.41,w*.78)
	var centre := (rise*rise-half*half)/w
	var spring := base+Vector3.UP*(h-rise)
	var glass := Vector3.BACK*.018
	var lip := Vector3.BACK*.22
	var thickness := clampf(w*.094,.092,.22)
	var saved := fine_detail
	var x := Vector3.RIGHT*half
	face(base-x,base+x,spring+x,spring-x,IRON,STONE)
	var last := x
	for k in range(1,7):
		var t := k/6.
		var reach := sqrt(maxf(0.,pow(half+centre,2)-pow(t*rise,2)))-centre
		var next := Vector3(maxf(.003,reach),rise*t,0.)
		var left := Vector3(-last.x,last.y,0)
		var right := Vector3(-next.x,next.y,0)
		face(spring+left,spring+last,spring+next,spring+right,IRON,STONE)
		for side: int in [-1,1]:
			var a := spring+(left if side<0 else next)
			var b := spring+(right if side<0 else last)
			var oa := spring+_rim_point(a-spring,centre,thickness)
			var ob := spring+_rim_point(b-spring,centre,thickness)
			var rim := BONE if k==6 else ASHLAR
			face(a+lip,b+lip,ob+lip,oa+lip,rim,STONE)
			fine_detail = true
			face(b+glass,b+lip,a+lip,a+glass,SLATE,STONE)
			face(oa+lip,ob+lip,ob,oa,SLATE,STONE)
			strip(a+lip*1.02,b+lip*1.02,thickness*.19,Vector3.BACK,BRONZE)
			fine_detail = saved
		last = next
	for side: int in [-1,1]:
		var foot := base+glass+x*side*.48+Vector3.UP*.072
		var head := spring+glass+x*side*.48
		var wing := x*.402
		var peak := head+Vector3.UP*rise*.52
		var dx := Vector2(wing.x,0)
		var dy := Vector2(0,head.y-foot.y)
		var top := Vector2(0,peak.y-foot.y)
		var tip := Vector2(x.x*.013,0)
		var pane := tint if side>0 else tint.lerp(Color("9e3933"),.36)
		face(foot-wing,foot+wing,head+wing,head-wing,pane,LIGHT)
		_chart([-dx,dx,dy+dx,dy-dx])
		face(head-wing,head+wing,peak+x*.013,peak-x*.013,pane,LIGHT)
		_chart([dy-dx,dy+dx,top+tip,top-tip])
		jamb((base+spring)*.5+lip*.5+Vector3.RIGHT*side*(half+thickness*.46),Vector3(thickness,h-rise,.22),ASHLAR)
		fine_detail = true
		for s: int in [-1,1]:
			strip(head+wing*s+glass,peak+glass,w*.044,Vector3.BACK,ASHLAR,STONE)
		var count := clampi(roundi((h-rise)/(.49*w)),3,7)
		for j in count:
			var a := foot.lerp(head,float(j)/count)+glass*1.4
			var b := foot.lerp(head,float(j+1)/count)+glass*1.4
			var mid := (a+b)*.5
			strip(a-wing,a+wing,.048,Vector3.BACK,IRON)
			for s: int in [-1,1]:
				strip(a,mid+wing*s,.026,Vector3.BACK,IRON)
				strip(mid+wing*s,b,.026,Vector3.BACK,IRON)
		fine_detail = saved
	jamb((base+spring)*.5+glass*4.,Vector3(w*.078,h-rise,.126),BONE)
	box(base+lip*.5,Vector3(w+thickness*3.,.14,.37),ASHLAR)
	fine_detail = true
	var at := spring+Vector3.UP*rise*.49+glass
	wheel(at,w*.146,w*.142,AMBER,LIGHT,8)
	wheel(at+lip*.48,w*.172,w*.045,BONE,STONE,8)
	for j in 3:
		var spoke := radial(j*PI/3.)*w*.133
		strip(at+lip*.38-spoke,at+lip*.38+spoke,w*.017,Vector3.BACK,BRONZE)
	box(base+Vector3(0,h,.113),Vector3(thickness*1.3,thickness*1.68,.28),BONE)
	fine_detail = saved

func pinnacle(p: Vector3, r: float, h: float, tint := BASALT):
	taper(p,h*.11,r*.72,r,ASHLAR,STONE,6)
	taper(p+Vector3.UP*h*.11,h*.07,r,r*.92,BRONZE,METAL,6)
	# Joined courses. Keep the full silhouette at either index LOD.
	taper(p+Vector3.UP*h*.18,h*.09,r*.92,r*.84,SLATE,ROOF,6)
	taper(p+Vector3.UP*h*.27,h*.60,r*.84,r*.185,tint,ROOF,6)
	var run := Vector2(0,sqrt(pow(h*.6,2)+pow(r*.655*cos(PI/6.),2)))
	var base := Vector2(r*.42,0)
	var cap := Vector2(r*.0925,0)
	for j in 6:
		_chart([-base,run-cap,run+cap,base],24-4*j)
	taper(p+Vector3.UP*h*.87,h*.08,r*.185,r*.112,BRONZE,METAL,6)
	taper(p+Vector3.UP*h*.95,h*.09,r*.112,.008,BRASS,METAL,6)

# Two weatherings, a plinth and a projecting capital on each wall pier.
func buttress(p: Vector3, h: float):
	var height := 0.
	for level in 3:
		var cap: float = h*[.19,.62,1.][level]
		var r := .46-.081*level
		var a := p+Vector3.UP*height
		box(a+Vector3(0,(cap-height)*.5,r*.74),Vector3(r*1.63,cap-height,r*1.82),SLATE)
		box(p+Vector3(0,cap,r*.8),Vector3(r*1.96,.17,2.*r),ASHLAR)
		box(p+Vector3(0,cap+.17,r*.85),Vector3(r*1.83,.12,1.91*r),BONE,STONE,Basis(Vector3.RIGHT,.33))
		height = cap+.09
	pinnacle(p+Vector3(0,h+.24,.26),.47,1.94)

# Crow-stepped verge wrapping the cut edge of the slate, on both ends.
func verge(width: float, eaves: float, ridge: float, z: float, bays: int):
	var saved := fine_detail
	box(Vector3(0,eaves,z),Vector3(width*2.,.48,.61),ASHLAR)
	for side: int in [-1,1]:
		var toe := Vector3(side*width,eaves,z)
		var peak := Vector3(0,ridge,z)
		beam(toe,peak,.54,.52,SLATE,STONE)
		fine_detail = true
		for j in bays:
			var a := toe.lerp(peak,float(j)/bays)
			var b := toe.lerp(peak,float(j+1)/bays)
			var level := (a+b)*.5
			var w := width/bays
			box(level+Vector3.UP*.24,Vector3(w,.47+b.y-a.y,.46),SLATE)
			if j<bays-1:
				box(Vector3(level.x,b.y+.49,z),Vector3(w+.082,.14,.65),BONE)
			elif side>0:
				box(Vector3(0,b.y+.49,z),Vector3(2.*w+.082,.14,.65),BONE)
			if j%3==0: pinnacle(Vector3(level.x,b.y+.55,z),.29,1.48)
		fine_detail = saved

func crest(at: Vector3, length: float, count: int):
	var saved := fine_detail
	beam(at,at+Vector3.BACK*length,.24,.28,BRONZE)
	fine_detail = true
	for j in count:
		var a := at+Vector3.BACK*(length*j/count)
		var b := a+Vector3.BACK*(length/count)
		var tip := (a+b)*.5+Vector3.UP*.51
		beam(a,tip,.083,.087,IRON)
		beam(b,tip,.083,.087,IRON)
		taper(tip-Vector3.UP*.12,.48,.114,.012,BRASS,METAL,4)
	fine_detail = saved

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
