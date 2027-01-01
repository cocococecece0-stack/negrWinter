extends "res://tools/interior_world/front_door.gd"
## Two independent boots may share one disposable XDG directory. --write-panel
## runs on the donor, --read-panel runs on the candidate. No JSON mutations.
const Doors=preload("res://tools/interior_world/households.gd")
const Coffee=preload("res://native/interior_world/homes/espresso.gd")
var args:=OS.get_cmdline_user_args()
var folder:=OS.get_environment("CAPTURE_DIR")

static func roof_probe(field,player,r)->Dictionary:
	# WinterFronts is a visual batch, not a physics body. Query actual triangles
	# in suite space. Six sightlines and the slab clearance are independent.
	var mesh:MeshInstance3D=field.get_node("Interiors/WinterFronts")
	var xform:Transform3D=r.global_transform.affine_inverse()*mesh.global_transform
	var origin:Vector3=r.to_local(player.camera.global_position)
	var hit:={}
	var top:=-INF
	var count:=0
	for surface in mesh.mesh.get_surface_count():
		var arrays:=mesh.mesh.surface_get_arrays(surface)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var ix:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		for k in range(0,ix.size(),3):
			var a:=xform*vertices[ix[k]]
			var b:=xform*vertices[ix[k+1]]
			var c:=xform*vertices[ix[k+2]]
			var bounds:=AABB(a,Vector3.ZERO).expand(b).expand(c)
			if not bounds.intersects(AABB(Vector3(-2.66,-5,-.81),Vector3(10.32,8.3,8.32))): continue
			count+=1
			top=maxf(top,bounds.end.y)
			for j in 6:
				var target:=Vector3(-1.8+j*1.74,.04,.58)
				if Geometry3D.segment_intersects_triangle(origin,target,a,b,c)!=null: hit[j]=true
	print("ROOF ",player.interior_world.lease," floor=",r.global_position.y," origin=",origin," triangles=",count," exterior_top=",r.global_position.y+top," gap=",-.198-top," hits=",hit.size(),"/6")
	return {"present":count>0 and mesh.is_visible_in_tree(),"clear":top<-.198 and hit.is_empty()}

func roof(r):
	var sample:=roof_probe(demo,p,r)
	check(sample.present,"exterior present")
	if not "--write-panel" in args:
		check(sample.clear,"clear underside and six rays")
	check(absf(r.to_local(p.global_position).y-.9)<.105 and p.is_on_floor(),"player supported")

func street(key:String)->Vector3:
	var origin:Vector3=demo.interiors.suites[key].get_parent_node_3d().global_position
	await spawn(origin+Vector3(0,0,4.66))
	await use_at(origin+Vector3(0,1.32,3.5))
	await go(origin+Vector3(0,0,2.308))
	check(stream.zone=="morozov/"+key and stream.inside,"enter "+key)
	return origin

func panel(reading:bool):
	var origin:Vector3=demo.interiors.suites.flat01.get_parent_node_3d().global_position
	if not reading:
		await street("flat01")
		await go(origin+Vector3(0,0,1.1))
		await go(origin+Vector3(1.8,0,1.1))
		await go(origin+Vector3(1.89,0,2.722))
		await use_at(stream.active.to_global(A.entrance("panel")+Vector3(0,1.38,.12)))
		await ticks(19)
	if stream.zone!="home/panel":
		check(false,"panel entry")
		return
	var r=stream.active
	check(stream.lease=="panel" and demo.world.progress[A.SLOT]=="panel","one address")
	roof(r)
	if not reading:
		check(perform("panel","coffee"),"brew")
		await ticks(35)
		await go(r.to_global(Vector3(3.57,0,5.25)))
		await use_at(r.to_global(r.LAMP))
		check(not r.lounge.visible and manager.kitchen.liquid.visible,"lamp off and coffee")
		check(demo.world.save_world(),"write panel")
		if "--write-panel" in args: return
	else:
		check(not r.lounge.visible and manager.kitchen.liquid.visible,"Continue recovered lamp and coffee")
		await go(r.to_global(Vector3(3.57,0,5.25)))
		aim_at(r.to_global(r.LAMP))
		await ticks(4)
		tap("REWIND")
		await ticks(16)
		check(r.lounge.visible and manager.kitchen.liquid.visible,"targeted rewind")
	await go(r.to_global(Vector3(2.58,0,6.01)))
	await leave_home(r,"morozov/flat01")
	await go(origin+Vector3(1.8,0,1.1))
	await go(origin+Vector3(0,0,1.1))
	await go(origin+Vector3(0,0,4.66))
	check(not stream.inside and p.is_on_floor(),"street")
	if reading:
		check(demo.world.save_world(),"save outside")
		check(await launch_field(false),"street continue")
		check(not stream.inside and not stream.lease,"no stale visit")

func leave_home(r,landing:String):
	var ref:WeakRef=weakref(r)
	await use_at(r.to_global(r.EXIT))
	check(stream.zone==landing and p.is_on_floor(),"return to "+landing)
	check(not ref.get_ref() and not stream.lease and not demo.world.progress.has(A.SLOT),"release "+landing)

func _run():
	if not OS.is_debug_build() or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	seed(16407)
	print("START ",Engine.get_version_info().string," renderer=",RenderingServer.get_current_rendering_method()," device=",RenderingServer.get_video_adapter_name()," build=",OS.get_environment("BUILD_SHA"))
	var reading:bool="--read-panel" in args
	if not await launch_field(not reading):
		push_error("BootShell failed")
		quit(1)
		return
	for key in ["flat01","flat02","shop","workshop"]:
		print("INDICES ",key," ",demo.interiors.suites[key].mesh.surface_get_array_index_len(0))
	await panel(reading)
	print("QUALIFICATION checks=",checks," issues=",issues)
	quit(int(not issues.is_empty()))

# Existing campaign gates for coverage. Travel and both door actions stay live.
func unlock_for_route():
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	check(demo.mission.completed,"district gate")
	city.signals=255
	demo.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7,"noctis_imprint":3,"noctis_belfry":7},true)
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(7)

func visit_home(id:String)->bool:
	var region:int=[0,8,9,10][A.city(id)]
	if region!=0: check(city.travel(region),"permitted route")
	if region==10: city.night_city.visit(2)
	var landing:String=A.DOORS.find_key(id)
	return await Doors.enter(self,landing)
