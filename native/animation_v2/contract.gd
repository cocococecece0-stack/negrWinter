extends RefCounted
## Contract shared by the actor, staging and spatial sound adapters.
const VERSION:=1
const PROFILE:=[&"Hips",&"Spine",&"Head",&"LeftUpperLeg",&"LeftLowerLeg",&"LeftFoot",&"RightUpperLeg",&"RightLowerLeg",&"RightFoot",&"LeftUpperArm",&"LeftLowerArm",&"RightUpperArm",&"RightLowerArm"]
const STREET:=[&"hips",&"chest",&"head",&"thigh_l",&"shin_l",&"boot_l",&"thigh_r",&"shin_r",&"boot_r",&"arm_l",&"fore_l",&"arm_r",&"fore_r"]
const SUIT:=[&"Pelvis",&"Spine",&"",&"ThighL",&"ShinL",&"",&"ThighR",&"ShinR",&"",&"UpperArmL",&"ForearmL",&"UpperArmR",&"ForearmR"]
const PARENTS:=[-1,0,1,0,3,4,0,6,7,1,9,1,11]
const ANCHORS:=[Vector3(0,.918,0),Vector3(0,.998,0),Vector3(0,1.508,0),
	Vector3(-.112,.918,0),Vector3(-.112,.496,-.02),Vector3(-.112,.108,-.014),
	Vector3(.112,.918,0),Vector3(.112,.496,-.02),Vector3(.112,.108,-.014),
	Vector3(-.247,1.372,0),Vector3(-.282,1.08,.02),Vector3(.247,1.372,0),Vector3(.282,1.08,.02)]
const SOCKETS:={"hand_l":10,"hand_r":12,"bracelet":12,"leg_l":3,"leg_r":6,"boot_l":5,"boot_r":8,
	"wing_l":1,"wing_r":1,"pack":1,"scarf":1}
const OFFSET:={"hand_l":Vector3(0,-.29,0),"hand_r":Vector3(0,-.29,0),"bracelet":Vector3(.08,-.116,.027),
	"wing_l":Vector3(-.134,.301,.277),"wing_r":Vector3(.134,.301,.277),"pack":Vector3(0,.28,.18),"scarf":Vector3(.12,.48,.11)}

static func mapping(rig:Skeleton3D) -> BoneMap:
	var map:=BoneMap.new()
	map.profile=SkeletonProfileHumanoid.new()
	for i in PROFILE.size():
		for label in [STREET[i],SUIT[i],PROFILE[i]]:
			if label!=&"" and rig.find_bone(label)>=0:
				map.set_skeleton_bone_name(PROFILE[i],label)
				break
	return map

static func indices(rig:Skeleton3D,map:BoneMap) -> PackedInt32Array:
	var ids:=PackedInt32Array()
	for name in PROFILE:
		var label:=map.get_skeleton_bone_name(name)
		ids.append(rig.find_bone(label) if label else -1)
	return ids

static func validate(rig:Skeleton3D,map:BoneMap,short_rig:=false,far:=false) -> PackedStringArray:
	var errors:=PackedStringArray()
	if not rig or not map or not map.profile is SkeletonProfileHumanoid:
		return PackedStringArray(["SkeletonProfileHumanoid required"])
	var ids:=indices(rig,map)
	for i in ids.size():
		var bone:=ids[i]
		if bone<0:
			if short_rig and i in [2,5,8] or far and i in [10,12]: continue
			errors.append(str(PROFILE[i])+" missing")
			continue
		if ids.find(bone)!=i: errors.append("duplicate joint "+str(i))
		var rest:=rig.get_bone_global_rest(bone)
		if not rest.is_finite() or absf(rest.basis.determinant()-1.)>.03: errors.append("invalid rest "+str(i))
		var parent:int=PARENTS[i]
		if parent<0: continue
		var k:=rig.get_bone_parent(bone)
		while k>=0 and k!=ids[parent]: k=rig.get_bone_parent(k)
		if k<0: errors.append("wrong parent "+str(i))
		if i in [4,5,7,8] and k>=0:
			var length:=rest.origin.distance_to(rig.get_bone_global_rest(k).origin)
			if length<.17 or length>.79: errors.append("length in metres "+str(i))
	if ids[3]>=0 and ids[6]>=0 and rig.get_bone_global_rest(ids[3]).origin.x>=rig.get_bone_global_rest(ids[6]).origin.x:
		errors.append("mirrored hips")
	return errors

static func neutral() -> Skeleton3D:
	var rig:=Skeleton3D.new()
	for i in PROFILE.size():
		rig.add_bone(PROFILE[i])
		var p:int=PARENTS[i]
		if p>=0: rig.set_bone_parent(i,p)
		var pos:Vector3=ANCHORS[i] if p<0 else ANCHORS[i]-ANCHORS[p]
		rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,pos))
	rig.reset_bone_poses()
	return rig
