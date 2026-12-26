extends SceneTree
## Native, deterministic controls and geometry checks; no external runner,
## remote service, browser or GPU readback required. No save state touched.
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)


func run() -> void:
	var chase := preload("res://native/chase.gd").new()
	var coarse := Vector2(3.13, -0.31)
	var fine := coarse
	var v := Vector3(-2,-2,23)
	for i in 30:
		coarse = chase.follow(coarse.x,coarse.y,v,1.0/30.0)
	for i in 120:
		fine = chase.follow(fine.x,fine.y,v,1.0/120.0)
	check(coarse.distance_to(fine)<0.002,"frame-rate independent camera")
	check(absf(angle_difference(fine.x,atan2(-v.x,-v.z))) < .01,"camera tracks actual flight velocity across branch cut")
	var base := Vector2(0.4,0.1)
	chase.nudge(Vector2(15,-3))
	var orbit: Vector2 = chase.view_angles(base,.016,true)
	check(orbit.x <= base.x+.621 and orbit.y >= base.y-.301,"bounded temporary orbit")
	for i in 120:
		orbit = chase.view_angles(base,1.0/60.0,true)
	check(orbit.distance_to(base)<.001,"orbit returns without touch")
	for i in 20:
		check(not chase.should_unfold(.016,false,false,false,-15,3.2),"no wings near ground")
	var count := 0
	for i in 15:
		if chase.should_unfold(.016,false,count>0,false,-15,31):
			count += 1
	check(count == 1,"auto deploy on sustained high fall")
	chase.cancel_auto()
	for i in 20:
		check(not chase.should_unfold(.016,false,false,false,-20,28),"manual dismissal is respected")
	chase.should_unfold(.016,true,false,false,0,0)
	check(not chase.cancel_until_ground,"next jump is rearmed on landing")
	for i in 20:
		check(not chase.should_unfold(.016,false,false,true,-20,28),"do not interrupt a web")
	var hero := preload("res://native/courier.gd").new()
	root.add_child(hero)
	var rig = hero.rig
	check(rig.get_bone_count()==10,"ten articulated cloth bones")
	var mesh: MeshInstance3D = rig.mesh_node
	check(mesh.mesh != null and mesh.skin != null and mesh.skin.get_bind_count()==10,"deformable native mesh and inverses")
	var a := mesh.mesh.surface_get_arrays(0)
	check(a[Mesh.ARRAY_VERTEX].size()>1000,"continuous profiled mesh")
	check(a[Mesh.ARRAY_TANGENT].size()==a[Mesh.ARRAY_VERTEX].size()*4,"tangents for scanned material")
	var n_blended := 0
	var normalized := true
	for i in a[Mesh.ARRAY_VERTEX].size():
		var first: float = a[Mesh.ARRAY_WEIGHTS][i*4]
		var second: float = a[Mesh.ARRAY_WEIGHTS][i*4+1]
		if first>0.01 and second>0.01:
			n_blended+=1
		if absf(first+second-1.0)>.001:
			normalized = false
	check(normalized and n_blended>=250,"joint deformation weights are normalized")
	for i in 75:
		hero.animate(1.0/60.0,Vector3(12,0,-2),false,false,0)
	check(hero.run>.98,"distance-driven gait engaged")
	check(absf(hero.legs[0][2].rotation.x)>.01,"independent boot compensation")
	var bone: int = rig.find_bone("ThighL")
	check(rig.get_bone_pose_rotation(bone).angle_to(hero.legs[0][0].quaternion)<.002,"skin follows accessories")
	for i in 90:
		hero.animate(1.0/60.0,Vector3(20,-8,0),true,false,0)
	check(hero.open>.99 and hero.run<.01,"glide transition")
	for i in 90:
		hero.animate(1.0/60.0,Vector3(14,6,-8),false,true,0)
	check(hero.hook>.99 and hero.open<.01,"swing pose")
	var whale := preload("res://native/leviathan.gd").new()
	root.add_child(whale)
	var smooth_silhouette := true
	for i in range(1,whale.PROFILE.size()-1):
		var x: float = whale.PROFILE[i].x
		var middle := whale._body(x,0.81)
		var tangent_in := (middle-whale._body(x-.01,.81))/.01
		var tangent_out := (whale._body(x+.01,.81)-middle)/.01
		smooth_silhouette = smooth_silhouette and tangent_in.distance_to(tangent_out)<.14
	check(smooth_silhouette,"whale silhouette differentiable at profile stations")
	check(whale.get_child_count()==1 and whale.get_child(0).mesh.get_surface_count()==1,"animated creature remains one native surface")
	whale.free()
	if failures.is_empty():
		print("NATIVE ACTOR PASS: ",a[Mesh.ARRAY_VERTEX].size()," suit vertices; ",n_blended," blended; 10 bones; gait / glide / web / chase / leviathan")
	hero.free()
	if not failures.is_empty():
		push_error(str(failures))
	quit(0 if failures.is_empty() else 1)
