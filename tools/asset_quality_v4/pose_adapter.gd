extends RefCounted
## QA-only retarget: transport driver and native courier publish the same ten labels.
## Copy a global pose delta, not the source's local rest quaternion.
const LEGACY={"Pelvis":"hips","Spine":"chest","ThighL":"thigh_l","ShinL":"shin_l",
	"ThighR":"thigh_r","ShinR":"shin_r","UpperArmL":"arm_l","ForearmL":"fore_l",
	"UpperArmR":"arm_r","ForearmR":"fore_r"}
const SOCKETS={"camera":"eyes","tow":"tow","ik_hand_l":"hand_l","ik_hand_r":"hand_r",
	"ik_foot_l":"boot_l","ik_foot_r":"boot_r","pack":"pack","chrono":"watch","wing_l":"wing_l",
	"wing_r":"wing_r","scarf":"scarf_0","cape_l":"hem_l0","cape_r":"hem_r0","belt_l":"belt_l0","belt_r":"belt_r0"}
const LABELS=["wheel","m10","door","panel"]
const FIXTURE=[Vector3(.136,.033,.017),Vector3(.176,-.252,-.58),Vector3(.256,-.173,-.61),Vector3(.184,-.094,-.631)]
const CURL=[Vector2(.8,.69),Vector2(.9,.84),Vector2(.73,.58),Vector2(.58,.045)]

static func retarget(source: Skeleton3D, dst: Skeleton3D):
	for label in LEGACY:
		var i:=source.find_bone(label)
		var j:=dst.find_bone(LEGACY[label])
		assert(i>=0 and j>=0)
		var pose:=source.get_bone_global_pose(i)*source.get_bone_global_rest(i).affine_inverse()
		dst.set_bone_global_pose(j,pose*dst.get_bone_global_rest(j))

static func hands(view, model: Node3D):
	for side in 2:
		var tag: String=["Left","Right"][side]
		var wrist=model.get_node(tag+"Wrist")
		wrist.transform=view.arms[side].transform
		var mat=wrist.get_node(tag).material_override
		mat.set_shader_parameter("grip",view.curl[side])
		mat.set_shader_parameter("index_grip",view.index_curl[side])

static func grasp(model: Node3D, side: int, fixture: int, turn:=0., radius:=.136) -> Vector3:
	var tag: String=["Left","Right"][side]
	var wrist=model.get_node(tag+"Wrist")
	var pin=wrist.get_node("Grip"+tag)
	var sign_x:=float(2*side-1)
	var target: Vector3=FIXTURE[fixture]*Vector3(sign_x,1,1)
	var axis:=Basis(Vector3.BACK,turn)
	if fixture==0:
		target.x=radius*sign_x
		target=axis*target
	wrist.basis=axis*Basis(Vector3.UP,.18*sign_x)*Basis(Vector3.BACK,sign_x*[1.2,.68,.3,.05][fixture])
	wrist.position=target-wrist.basis*pin.position
	var mat=wrist.get_node(tag).material_override
	mat.set_shader_parameter("grip",CURL[fixture].x)
	mat.set_shader_parameter("index_grip",CURL[fixture].y)
	return target
