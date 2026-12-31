extends "res://tools/animation_v2/street.gd"
## Measure the rendered fixture faces, independently of body colliders.
## Only this offline test walks triangle arrays.
var samples:={}
var gaps:={}
var swung:=INF
var order:=[]

func sample_surface(ref):
	var owner:Node3D=ref.node.get_ref()
	if ref.id==&"panel_switch":
		owner=p.interiors.cabinet_door.get_parent_node_3d()
	var parts=owner.find_children("*","MeshInstance3D",true,false)
	if owner is MeshInstance3D:parts.append(owner)
	var origin:Vector3=ref.point
	var normal:Vector3=ref.normal
	var axes=Basis.looking_at(-normal,Vector3.UP)
	var hits:={}
	for mesh in parts:
		if not mesh.mesh or not mesh.is_visible_in_tree() or mesh.visibility_range_begin>0:continue
		if not mesh.get_aabb().grow(.48).has_point(mesh.to_local(origin)):continue
		var local:Transform3D=Transform3D(axes,origin).affine_inverse()*mesh.global_transform
		var faces:PackedVector3Array=local*mesh.mesh.get_faces()
		var extent:=-INF
		var center:=-INF
		for i in range(0,faces.size(),3):
			var a=faces[i]
			var b=faces[i+1]
			var c=faces[i+2]
			if minf(a.x,minf(b.x,c.x))>.071 or maxf(a.x,maxf(b.x,c.x))<-.071:continue
			if minf(a.y,minf(b.y,c.y))>.059 or maxf(a.y,maxf(b.y,c.y))<-.059:continue
			for delta in [Vector3.ZERO,Vector3.LEFT*.048,Vector3.RIGHT*.048,Vector3.DOWN*.031,Vector3.UP*.031]:
				var hit=Geometry3D.ray_intersects_triangle(delta+Vector3.BACK*.35,Vector3.FORWARD,a,b,c)
				if hit is Vector3 and hit.z>-.29:
					extent=maxf(extent,hit.z)
					if delta==Vector3.ZERO:center=maxf(center,hit.z)
		if is_finite(extent):hits[mesh.name]=Vector2(center,extent)
	if hits:
		var outer:=-INF
		for result in hits.values():outer=maxf(outer,result.y)
		gaps[ref.id]=outer
	print("CONTACT_PATCH ",ref.id," ",hits)
	return hits

func ticks(n:int):
	for i in n:
		await physics_frame
		if not v or not is_instance_valid(v) or v.hands.active.is_empty():continue
		var ref=v.hands.active
		if ref.id not in order:
			order.append(ref.id)
			sample_surface(ref)
		var arm=p.viewmodel.arms[1]
		swung=minf(swung,v.hands.arc_gap)
		if not arm.visible:continue
		var nearest:=INF
		# Every attached part contributes, not just child zero.
		for part in arm.find_children("*","MeshInstance3D",true,false):
			if not part.mesh or not part.visible:continue
			var box=part.get_aabb()
			for corner in 8:
				var point=part.to_global(box.get_endpoint(corner))
				nearest=minf(nearest,ref.normal.dot(point-ref.point))
		samples[ref.id]=minf(samples.get(ref.id,INF),nearest)

func run():
	assert(args.has("--disposable") and args.has("--touch") and not FileAccess.file_exists("user://tide.cfg"))
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await ticks(6)
	game=current_scene
	game.ui.toggle("")
	game.ui.touch.press(KEY_M)
	game.ui.touch.press(KEY_8)
	await ticks(hz)
	game=current_scene
	v=game.get_node("MotionV2")
	p=game.player
	pad=game.get_node("TouchControls")
	v.action_impact.connect(impact)
	for ref in v.hands.targets(p):
		sample_surface(ref)
	await fixtures()
	check(order==[&"panel_lid",&"panel_switch",&"M10",&"Severny14"],"all contact patches")
	for name in order:check(samples.get(name,-1.)>=.0079,"whole wrist "+name)
	for name in order:
		check(absf(gaps.get(name,INF))<.002,"visible surface "+name)
	check(swung>=.0079 and is_finite(swung),"moving leaf")
	print("LEAF min_m=",swung)
	print("CONTACTS hz=",hz," min_m=",samples," errors=",errors)
	game.queue_free()
	await ticks(9)
	quit(int(not errors.is_empty()))
