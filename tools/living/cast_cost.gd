extends SceneTree
## Isolate the cost of posing a mixed crowd from GPU and world generation.
## Run this same file with --headless --script /absolute/path -- --touch.
const Walker = preload("res://native/aurelia_walker.gd")
func _initialize(): call_deferred("_run")

func _run():
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position.y = 1.6
	var line := Node3D.new()
	root.add_child(line)
	var actors: Array[Walker] = []
	for i in 24:
		var actor := Walker.new()
		line.add_child(actor)
		actor.setup(Color.WHITE,i,["Winter","Office","Dock","Guild"][i%4])
		actor.position = Vector3(i%3-1,0.,(-1. if i<12 else 1.)*[6.,18.,37.,52.][i%4])
		actors.append(actor)
	var runs := []
	for batch in 6:
		var start := Time.get_ticks_usec()
		for frame in 120:
			for a in actors:
				a.pose((frame+batch*120)*.022,1.32)
				a._process(1./60.)
		if batch>0: runs.append((Time.get_ticks_usec()-start)/120.)
	runs.sort()
	print("24 walkers / 12 behind, median us per step ",runs[2]," batches ",runs)
	line.free()
	quit()
