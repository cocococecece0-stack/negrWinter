extends Node3D
## The archive mechanism lives entirely above the 32 m passage. The clock
## in the lower workshop remains the timepiece. This train turns the hands
## of the upper astronomical register, without touching bell or quest state.
const M = preload("res://native/noctis_masonry.gd")
const BRONZE := Color("89603b")
const GREEN := Color("405c58")
const STEEL := Color("41424a")
const STONE := Color("776e68")
const SHAFT := Vector3.BACK
const CENTRE := Vector3(0,7.08,1.09)
const AXLES := [Vector3(-.47,0,.209),Vector3(.94,0,.209)]
const TEETH := [24,12]
const RADII := [.94,.47]
var wheels: Array[MeshInstance3D] = []
var angle := 0.

# A single vertex ring is the tooth root. Cut the web out between spokes.
static func _gear(r: float, n: int, patina: Color) -> ArrayMesh:
	var m := M.new()
	var hub := .146
	var root := r-.077
	var step := TAU/n
	var z := SHAFT*.062
	for j in n:
		var u := m.radial(j*step)
		var v := m.radial((j+1)*step)
		var a := m.radial((j+.19)*step)*root
		var b := m.radial((j+.32)*step)*(r+.05)
		var c := m.radial((j+.68)*step)*(r+.05)
		var d := m.radial((j+.81)*step)*root
		m.face(u*(root-.105)+z,u*root+z,v*root+z,v*(root-.105)+z,patina,M.METAL)
		m.face(a+z,b+z,c+z,d+z,patina,M.METAL)
		var path := [u*root,a,b,c,d,v*root]
		for i in 5:
			var left: Vector3 = path[i]
			var right: Vector3 = path[i+1]
			m.face(left,right,right+z,left+z,STEEL if i!=2 else M.BRONZE,M.METAL)
		m.face(v*(root-.105),u*(root-.105),u*(root-.105)+z,v*(root-.105)+z,GREEN,M.METAL)
		if j%(n/6)==0: m.beam(u*.069+z*.42,u*(root-.054)+z*.42,.061,.052,patina)
	m.wheel(z,hub,hub-.003,patina,M.METAL,16)
	m.wheel(z+SHAFT*.018,.082,.081,M.IRON,M.METAL,12)
	return m.bake()

static func register(body: Node3D, m: M):
	# Saddle feet bear on the existing arch at x=+/-2.6.
	for s in [-1.,1.]:
		var foot := CENTRE+Vector3(s*2.69,-1.14,-.99)
		m.beam(foot,CENTRE+Vector3(s*1.36,-.87,0),.34,.34,STEEL)
		m.beam(foot+Vector3.UP*1.42,CENTRE+Vector3(s*1.41,.75,0),.215,.29,GREEN)
		m.beam(foot,CENTRE+Vector3(s*1.92,-1.31,-.78),.25,.19,STONE,M.STONE)
	m.wheel(CENTRE,1.834,1.83,M.BASALT,M.STONE,36)
	m.wheel(CENTRE+SHAFT*.039,1.82,.245,GREEN,M.METAL,36)
	for i in 36:
		var u := m.radial(i*TAU/36.)
		var v := m.radial((i+1)*TAU/36.)
		m.face(CENTRE+u*1.843,CENTRE+v*1.843,CENTRE+v*1.843+SHAFT*.488,CENTRE+u*1.843+SHAFT*.488,STEEL,M.METAL)
		if i%3==0:
			var p := CENTRE+SHAFT*.501
			m.strip(p+u*1.639,p+u*1.81,.047,SHAFT,M.BRASS)
	m.wheel(CENTRE+SHAFT*.489,1.855,.245,BRONZE,M.METAL,36)
	for axis in AXLES:
		var pin: Vector3 = CENTRE+axis-SHAFT*.04
		m.box(pin,Vector3(.114,.117,.379),STEEL,M.METAL)
	var train := new()
	train.name = "ArchiveRegister"
	body.add_child(train)
	train.transform = m.pose.translated_local(CENTRE)
	for i in 2:
		var wheel := M.place(train,_gear(RADII[i],TEETH[i],BRONZE if i==0 else GREEN),"Train%d"%i,57.)
		wheel.position = AXLES[i]
		train.wheels.append(wheel)

func _process(dt: float):
	if not is_visible_in_tree(): return
	var camera := get_viewport().get_camera_3d()
	if not camera or camera.global_position.distance_squared_to(global_position)>64.*64.: return
	angle = fposmod(angle+dt*.168,TAU)
	wheels[0].rotation.z = angle
	wheels[1].rotation.z = PI/12.-angle*2.

# Existing rail centres are at +/-2.4 m from the path. Wrought shoes cap
# the stone parapet every 8 m, matching the brazier sockets on both spans.
static func coping(m: M, archive: bool):
	for side in [-1.,1.]:
		for j in 5:
			var p := Vector3(side*2.38,1.647,16.-8.*j)
			m.taper(p-.36*Vector3.UP,.35,.149,.227,STONE,M.STONE,6)
			m.taper(p,.121,.262,.209,BRONZE,M.METAL,8)
			if j==4: continue
			var height := .25 if archive else .34
			var prev := p+Vector3.UP*.065
			for i in range(1,9):
				var q := p+Vector3(0,.065+height*absf(sin(PI*i*.25)),-i)
				m.beam(prev,q,.077,.091,BRONZE if archive else GREEN)
				if i%2==0: m.beam(q,q-Vector3.UP*(q.y-1.59),.066,.07,STEEL)
				prev = q
