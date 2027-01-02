extends "res://tools/perf/wave9_slot6_route.gd"
## This driver can be passed as an absolute --script to either imported tree.
## No game classes are preloaded. Seed permits only AFTER new game and movement.
var hz:=30
var crossings:=0
var duplicates:=0
var promotions:=0
var moved:=0.
var sample_start:=0
var transfers:=0
var cold_checks:=0
var last_hidden:=0
var old_roots:Array[WeakRef]=[]
var seams:=PackedInt64Array()

func distribution(label:String,series:PackedInt64Array):
	if series.is_empty():return
	series.sort()
	var n:=series.size()
	print("DIST ",label," n=",n," p50=",series[ceili(n*.5)-1]," p95=",series[ceili(n*.95)-1]," p99=",series[ceili(n*.99)-1]," max=",series[-1])

func inspect_view(g,tag:String):
	var mats:={}
	var mesh_ids:={}
	var textures:={}
	for n in g.find_children("*","GeometryInstance3D",true,false):
		var mesh:Mesh
		if n is MeshInstance3D:mesh=n.mesh
		elif n is MultiMeshInstance3D and n.multimesh:mesh=n.multimesh.mesh
		if not mesh:continue
		mesh_ids[mesh.get_instance_id()]=true
		if n.material_overlay:mats[n.material_overlay]=true
		for i in mesh.get_surface_count():
			var mat=n.get_active_material(i) if n is MeshInstance3D else n.material_override
			if not mat:mat=mesh.surface_get_material(i)
			if mat:mats[mat]=true
	for mat in mats:
		for prop in mat.get_property_list():
			if prop.type!=TYPE_OBJECT:continue
			var val=mat.get(prop.name)
			if val is Texture:textures[val.get_instance_id()]=true
	var cam:Camera3D=root.get_camera_3d()
	print("VIEW ",tag," meshes=",mesh_ids.size()," materials=",mats.size()," textures=",textures.size(),
		" camera=",cam.global_position," rotation=",cam.global_rotation," fov=",cam.fov," weather=",g.get_node("Weather").mode,
		" tiles=",g.districts.tiles.size()," horizon=",g.districts.horizon.residents.size()," cells=",g.districts.country.cells.size())
	stage(tag)

func equip(g):
	g.mission._set_stage(3)
	g.mission._process(.016)
	if not g.transit.opened:g.transit.toggle()
	g.transit.choose(0)
	g.districts.signals=255
	g.world.progress.merge({"relays":255,"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)

func note_seam(city,prior:Dictionary):
	crossings+=1
	for key in city.tiles:
		if prior.has(key) or not city.horizon.residents.has(key):continue
		var tile=city.tiles[key]
		check(tile.visible and tile.can_process() and PhysicsServer3D.body_get_space(tile.get_rid()).is_valid(),"active physical tile")
		if not tile.has_meta("parcels"):continue
		var lots=tile.get_meta("parcels")
		var horizon=city.horizon.residents[key].lots
		if lots.is_empty() or horizon.is_empty():continue
		promotions+=1
		if not is_same(lots[0],horizon[0]):duplicates+=1
		check(lots.size()==horizon.size() and lots[0].id==horizon[0].id,"parcel identity")
	for k in prior:
		if not city.tiles.has(k):old_roots.append(weakref(prior[k]))

func visit(g,id:int,seconds:int,loop:int):
	var city=g.districts
	var p=g.player
	var last_chart=city.chapter if city.chapter else (city.line if city.line else city.night_city)
	if last_chart and id!=city.district:old_roots.append(weakref(last_chart))
	var t:=Time.get_ticks_usec()
	var accepted:bool=city.travel(id)
	var elapsed:=Time.get_ticks_usec()-t
	check(accepted and city.district==id,"region "+str(id))
	if not accepted:return
	print("TRANSFER id=",id," us=",elapsed," mem=",OS.get_static_memory_usage()," peak=",OS.get_static_memory_peak_usage())
	transfers+=1
	for i in 36:await physics_frame
	check(city.tiles.size()==25 and p.is_inside_tree() and not paused,"active cells")
	for handle in old_roots:check(handle.get_ref()==null,"retired node retained")
	old_roots.clear()
	var tag:="%d.%d"%[loop,id]
	stats("enter"+tag)
	if loop==0:inspect_view(g,"hot"+tag)
	p.rotation.y=0.
	var prior:Dictionary=city.tiles.duplicate()
	var center:Vector2i=city.center
	var pos:Vector3=p.position
	frames.clear()
	var start:=Time.get_ticks_usec()
	last=start
	var n:=0
	while (Time.get_ticks_usec()-start<seconds*1000000 if "--sustain" in args else n<seconds*hz):
		p.touch_move=Vector2(0,1 if n%(8*hz)<4*hz else -1)
		if n>0 and n%(10*hz)==0:p.toggle_view()
		var before:=Time.get_ticks_usec()
		await physics_frame
		var dt:=Time.get_ticks_usec()-before
		if city.center!=center:
			note_seam(city,prior)
			seams.append(dt)
			center=city.center
			prior=city.tiles.duplicate()
		if "approach" in city:
			var row=city.approach.ready
			check(row.size()<=5,"bounded row")
			if row.size()!=last_hidden:
				for k in row:
					var body:StaticBody3D=row[k]
					check(not city.tiles.has(k) and not body.is_visible_in_tree() and not body.can_process(),"no early render")
					check(not PhysicsServer3D.body_get_space(body.get_rid()).is_valid(),"no early collision")
					cold_checks+=1
				last_hidden=row.size()
		if n%hz==0:
			check(p.position.is_finite() and p.position.y > -5. and city.tiles.size()==25,"supported grid")
			if not errors.is_empty():break
		moved+=pos.distance_to(p.position)
		pos=p.position
		n+=1
	p.touch_move=Vector2.ZERO
	stats("walk"+tag)
	stage("end"+tag)
	print("LIVE elapsed_s=",(Time.get_ticks_usec()-sample_start)/1000000," crossings=",crossings," new=",promotions," duplicate=",duplicates," moved=",snappedf(moved,.1)," active=",city.horizon.residents.size()," orphans=",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check(g.world.save_world(),"region save")
	for i in 4:await physics_frame

func session():
	var g=current_scene
	equip(g)
	sample_start=Time.get_ticks_usec()
	var sustain:bool="--sustain" in args
	var loop:=0
	while errors.is_empty():
		for id in [0,8,9,10,1]:
			await visit(g,id,36 if sustain else (12 if id<8 else 3),loop)
			if not errors.is_empty():break
		loop+=1
		if not sustain or Time.get_ticks_usec()-sample_start>=900000000:break
	distribution("seam_us",seams)
	if "approach" in g.districts:
		var a=g.districts.approach
		print("APPROACH built=",a.built," taken=",a.used," discarded=",a.discarded," pending=",a.ready.size()," longest_us=",a.slowest_us," cold_checks=",cold_checks)
		check(a.used>0 and cold_checks>0,"staging exercised")
	check(moved>15 and crossings>0,"walking and streaming")
	if "--unique" in args:check(duplicates==0 and promotions>0,"one survey per promoted cell")
	if errors.is_empty():
		check(g.districts.travel(0),"home")
		for i in 32:await physics_frame
		check(g.world.save_world(),"save after return")
		inspect_view(g,"home")

func run():
	if not OS.is_debug_build() or "--disposable" not in args or not OS.get_environment("XDG_DATA_HOME").contains("w4-fixture-"):
		quit(2)
		return
	hz=30 if "--30hz" in args else 60
	Engine.physics_ticks_per_second=hz
	seed(14019)
	process_frame.connect(tick)
	print("W11 ",Engine.get_version_info().string," ",RenderingServer.get_current_rendering_method()," ",DisplayServer.get_name()," hz=",hz)
	check(await journey(true),"new")
	if errors.is_empty():await session()
	if current_scene:unload_current_scene()
	for i in 20:await process_frame
	old_roots.clear()
	stage("unloaded")
	check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==0,"orphans")
	print("W11_END transfers=",transfers," errors=",errors)
	quit(int(not errors.is_empty()))
