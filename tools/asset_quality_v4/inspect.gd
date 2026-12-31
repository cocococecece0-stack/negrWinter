extends SceneTree
const Catalog=preload("res://assets/skins/v4/catalog.tres")
const Profile=preload("res://assets/characters/hero_v4/humanoid.tres")
var checks:=0
var people:=0
var outfits:=0

func _initialize(): call_deferred("_run")

func verify(ok: bool, message: String):
	if not ok:
		push_error(message)
		quit(1)
	checks+=1

func inspect(rig, tier: String, actor: bool):
	root.add_child(rig)
	var sk: Skeleton3D=rig.find_children("*","Skeleton3D")[0]
	verify(rig.find_children("*","Skeleton3D").size()==1,"multiple skeletons")
	if actor:
		var layout=JSON.parse_string(FileAccess.get_file_as_string(Catalog.BODY+"rig.json"))
		verify(sk.get_bone_count()==layout.rest.size(),"bone count")
		for row in layout.rest:
			var k=sk.find_bone(row.name)
			verify(k>=0,"joint "+row.name)
			var x: Transform3D=sk.get_bone_global_rest(k)
			for j in 3:
				for i in 4: verify(absf((x.origin if i==3 else x.basis[i])[j]-row.world[j][i])<.0001,"bind "+row.name)
		for label in layout.map: verify(Profile.get_skeleton_bone_name(label)==StringName(layout.map[label]),"profile "+label)
		for part in rig.find_children("*","MeshInstance3D",true,false):
			verify(part.skin!=null and part.get_node(part.skeleton)==sk,"bind "+part.name)
		for bone in ["arm_l","fore_r","shin_l","hand_l","index_2_r","scarf_2","hem_r1"]:
			var id:=sk.find_bone(bone)
			var rest=sk.get_bone_rest(id)
			sk.set_bone_pose_rotation(id,rest.basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,.45))
			verify(sk.get_bone_global_pose(id).is_finite(),"pose "+bone)
		if tier!="far":
			var face=rig.find_child("Portrait",true,false)
			if not face: face=rig.find_child("North12",true,false)
			for name in ["Blink","Smile","AA","OH","MBP"]:
				var i=face.find_blend_shape_by_name(name)
				verify(i>=0,"expression "+name)
				face.set_blend_shape_value(i,.5)
				verify(face.get_blend_shape_value(i)>.47,"weight")
	rig.free()

func _run():
	for tier in Catalog.TIERS:
		for key in Catalog.outfits:
			var hero=Catalog.courier(key,tier)
			inspect(hero,tier,true)
			outfits+=1
			if tier!="far":
				var arms=Catalog.first_person(key,tier)
				root.add_child(arms)
				verify(arms.find_child("Glass",true,false)!=null,"crystal")
				for side in ["Left","Right"]:
					var w=arms.get_node(side+"Wrist")
					var pin=w.get_node("Grip"+side)
					for q in [-.46,0.,.46]:
						var test:=Vector3(.132 if side=="Right" else -.132,.033,.017)
						w.rotation.z=q
						w.position=test-w.basis*pin.position
						verify(pin.global_position.distance_to(test)<.001,"grip pivot")
				arms.free()
		for key in Catalog.citizens:
			inspect(Catalog.citizen(key,tier),tier,key=="north12" and tier!="far")
			people+=1
	verify(not Catalog.resolve("monsoon",{"visor":"visor1"}).has("visor"),"hood")
	for cut in ["vesper","aviator"]:
		verify(not Catalog.resolve(cut,{"pack":"pack0"}).has("pack"),"rear clearance")
	verify(Catalog.resolve("missing").cut=="frost","fallback")
	print("CAST ",outfits," + ",people," checks ",checks)
	quit()
