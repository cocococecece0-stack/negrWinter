extends SceneTree
const Bank=preload("res://native/animation_v2/bank.gd")
func _initialize(): call_deferred("run")
func run():
	var bank:=Bank.new()
	root.add_child(bank)
	await process_frame
	var hashes:={}
	for id in Bank.LIB.get_animation_list():
		var clip:=Bank.LIB.get_animation(id)
		assert(clip.get_track_count()==14)
		var frames:=[]
		for i in 17:
			var pose:=Bank.sample(id,clip.length*float(i)/17.)
			assert(pose[13].y>.4 and absf(pose[13].x)<=.101)
			for j in 13: assert(pose[j].is_normalized())
			frames.append(pose)
		assert(not hashes.has(hash(frames)),str(id))
		hashes[hash(frames)]=id
		if clip.loop_mode:
			for j in 13: assert(clip.track_get_key_value(j,0).angle_to(clip.track_get_key_value(j,clip.track_get_key_count(j)-1))<.002)
	assert(hashes.size()>=35)
	for mode in Bank.MODES:
		for i in 8:
			var dir:=Vector2.UP.rotated(-PI*.25*i)
			var name:String=mode+"_"+Bank.KEYS[i]
			for phase in [.23,.57,.93]:
				var pose:=bank.travel(mode,dir,phase)
				var expected:=Bank.sample(name,phase)
				assert(pose[3].angle_to(expected[3])<.005,str([name,phase,pose[3],expected[3]]))
				assert(pose[13].distance_to(expected[13])<.003)
	print("CLIPS_PASS unique=",hashes.size()," BlendSpace2D=4 directions=32 seek=96")
	bank.queue_free()
	await process_frame
	quit()
