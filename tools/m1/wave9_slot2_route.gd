extends "res://tools/m1/drive.gd"
## Keep every production steering, traffic, chart transfer and resume assertion.
## These are real wall clock intervals between physics callbacks, not GPU times.
var samples: Array[int] = []
var stamp := 0
var max_cells := 0
var max_jobs := 0
var max_uploads := 0
var previous_uploads := 0
var peak_nodes := 0
var peak_resources := 0
var peak_memory := 0

func record():
	var now := Time.get_ticks_usec()
	if stamp: samples.append(now-stamp)
	stamp = now
	max_jobs = maxi(max_jobs,w.jobs.size())
	max_cells = maxi(max_cells,w.cells.size())
	max_uploads = maxi(max_uploads,w.uploads-previous_uploads)
	previous_uploads = w.uploads
	peak_nodes = maxi(peak_nodes,get_node_count())
	peak_resources = maxi(peak_resources,int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)))
	peak_memory = maxi(peak_memory,OS.get_static_memory_usage())

func finish(tag: String):
	physics_frame.disconnect(record)
	samples.sort()
	assert(samples.size()>1 and max_jobs<=3)
	var n := samples.size()-1
	print("STREAM ",JSON.stringify({"tag":tag,"hz":hz,"samples":n+1,"max_cells":max_cells,
		"max_jobs":max_jobs,"max_uploaded_per_tick":max_uploads,"peak_commit_us":w.peak,
		"nodes":peak_nodes,"resources":peak_resources,"static":peak_memory,
		"p50_us":samples[n/2],"p95_us":samples[int(n*.95)],"p99_us":samples[int(n*.99)],"max_us":samples[n]}))
	samples.clear()
	max_cells = 0
	max_jobs = 0
	max_uploads = 0
	peak_nodes = 0
	peak_resources = 0
	peak_memory = 0
	stamp = 0

func mount(i: int, dir: int):
	previous_uploads = w.uploads
	physics_frame.connect(record)
	await super.mount(i,dir)
	finish("mount")

func route(index: int, goal: int, dir: int):
	physics_frame.connect(record)
	await super.route(index,goal,dir)
	finish("drive")
