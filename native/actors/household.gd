extends RefCounted
## Scene-local visual lease. No schedules, names from save slots or actor contacts.
const Looks=preload("looks.gd")
const Rig=preload("../animation_v2/contract.gd")
const Bank=preload("../animation_v2/bank.gd")
const ROOT="res://assets/characters/household_v4/"
const LENGTH={"child":.86,"teen":1.23,"adult":1.42}
var art:Node3D
var skeleton:Skeleton3D
var indices:PackedInt32Array
var axis:Quaternion
var stage:=""
var role:=""
var far:=false
var rest:Vector3
var gaze:=0.

func release():
	if is_instance_valid(art):art.free()
	art=null
	skeleton=null
	stage=""
	role=""
	gaze=0.

func mount(host:Node3D,age:String,distant:bool,adult_id:="")->bool:
	if age not in ["infant","child","teen","adult"]:return false
	if adult_id and (age!="adult" or not Looks.PARTNERS.has(adult_id)):return false
	var tier:="far" if distant else "mobile"
	var model:Node3D
	if age=="adult":
		var key:String=Looks.PARTNERS.get(adult_id,["relay"])[0]
		model=Looks.Catalog.citizen(key,tier)
	else:
		var path:=ROOT+tier+"/"+age+".glb"
		if not ResourceLoader.exists(path):return false
		model=load(path).instantiate()
		var id:=2 if age=="child" else 9
		var textile=Looks.Catalog.Wardrobe.material(id,"mobile_far" if distant else "mobile",Color(Looks.Catalog.Wardrobe.DYE[id]))
		for part in model.find_children("*","MeshInstance3D",true,false):
			Looks.Catalog._dress(part,textile,tier)
	var bones=model.find_children("*","Skeleton3D",true,false)
	if age!="infant":
		if bones.size()!=1 or not Rig.validate(bones[0],Rig.mapping(bones[0]),false,distant).is_empty():
			model.free()
			return false
	release()
	stage=age
	role=adult_id
	far=distant
	art=model
	host.add_child(art)
	if stage=="infant":return true
	skeleton=bones[0]
	indices=Rig.indices(skeleton,Rig.mapping(skeleton))
	var pelvis:=skeleton.get_bone_rest(indices[0])
	rest=pelvis.origin
	axis=pelvis.basis.get_rotation_quaternion()
	return true

func show_pose(metres:float,at_seconds:float,moving:bool):
	if not is_instance_valid(skeleton) or not art.is_visible_in_tree():return
	var clip:="walk_f" if moving else "breathe"
	var phase:=fposmod(metres/float(LENGTH[stage]),1.)*Bank.LIB.get_animation(clip).length if moving else at_seconds
	var sample:=Bank.sample(clip,phase)
	var inv:=axis.inverse()
	for i in 13:
		if indices[i]<0:continue
		var rotation:Quaternion=sample[i]
		if i==2 and not moving and not is_zero_approx(gaze): rotation=Quaternion(Vector3.UP,gaze)*rotation
		if stage=="child" and i in [9,11]:
			rotation=Quaternion(Vector3.BACK,-.13 if i==9 else .13)*rotation
		var q:=rotation*axis
		skeleton.set_bone_pose_rotation(indices[i],q if i==0 else inv*q)
	skeleton.set_bone_pose_position(indices[0],rest+(sample[13]-Rig.ANCHORS[0])*rest.y/.918)

func profile()->Dictionary:
	return {"version":1,"stage":stage,"adult_id":role,"portrait":Looks.portrait(role),
		"carried":stage=="infant","social_pair":stage=="adult" and role!="","allowed_target":false}
