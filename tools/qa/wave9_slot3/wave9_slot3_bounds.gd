extends SceneTree

func _initialize(): call_deferred("run")

func run():
	if not "--disposable" in OS.get_cmdline_user_args() or FileAccess.file_exists("user://tide.cfg"):
		quit(2)
		return
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await scene_changed
	var city=current_scene.city
	var driver=current_scene.car
	var local=driver.handling.vicinity
	var pilot=current_scene.flight.vicinity
	var expected:int=city.solids.size()
	var original:int=local.scans
	var samples:=0
	var included:=0
	var probes:=0
	for i in city.solids.size():
		var b:AABB=city.solids[i][0]
		var point:=b.get_center()+Vector3(float(i%4)*2.,1.,float(i%6)*.8)
		var radius:=float(i%10)+.3
		var subset:Array=local.query(city,point,radius)
		for row in city.solids:
			var other:AABB=row[0]
			if other.position.x>point.x+radius or other.end.x<point.x-radius: continue
			if other.position.z>point.z+radius or other.end.z<point.z-radius: continue
			assert(subset.has(row))
			probes+=1
		samples+=1
		included+=subset.size()
	assert(local.cut>0 and local.scans>original and included<expected*samples)
	var scans:int=local.scans
	var eye:=Vector3(713.,2.,-81.)
	for i in 240:
		var pt:=eye+Vector3.FORWARD*i*.1
		local.query(city,pt,4.)
		assert(pilot.query(city,pt,4.)==local.query(city,pt,4.))
	assert(local.scans<=scans+2)
	assert(local.query(city,eye,60.).size()==expected)
	# Same-size replacement, immediate visibility and unload. Neither original
	# city geometry nor registration code is edited.
	var marker:=Node3D.new()
	city.add_child(marker)
	var pos:=Vector3(8000.,0.,8200.)
	city.solids.append([AABB(pos+Vector3.ONE*99.,Vector3.ONE),marker])
	assert(not driver.blocked(pos))
	city.solids.pop_back()
	city.solids.append([AABB(pos-Vector3(.2,0,.2),Vector3.ONE),marker])
	assert(driver.blocked(pos) and pilot.query(city,pos,1.).has(city.solids.back()))
	marker.hide()
	assert(not driver.blocked(pos))
	marker.show()
	assert(driver.blocked(pos))
	city.solids.pop_back()
	marker.free()
	assert(not driver.blocked(pos) and city.solids.size()==expected)
	print("WAVE9_SLOT3_BOUNDS_PASS solids=",expected," prefix=",local.cut,
		" queries=",samples," hits=",probes," submitted=",included," full=",samples*expected)
	unload_current_scene()
	for i in 6: await process_frame
	quit(0)
