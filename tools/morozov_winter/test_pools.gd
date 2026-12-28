extends SceneTree
## Check both limits with the exact pole transforms, including the gap
## at the central crossing and the maximum overlap between tile rows.
const Stream = preload("res://native/morozov_props/street_stream.gd")
const Pool = preload("res://native/morozov_props/pools.gd")

func _initialize():
	var owner := Node3D.new()
	root.add_child(owner)
	for mobile in [true,false]:
		var pool := Pool.new()
		pool.mobile = mobile
		var peak := 0
		for district in 8:
			var poses := {district:Stream.layout(district==0)}
			for pose in Stream.layout(false):
				poses[district].append(pose.translated(Vector3(0,0,100)))
			pool.active = true
			for z in range(18,65):
				for x in [0,6,14]:
					var eye := Vector3(x,1,z)
					pool.update(owner,eye,poses,Stream.STYLES)
					var lit := 0
					var wanted := 0
					for pose in poses[district]:
						var source: Vector3 = pose*Pool.HEAD[Stream.STYLES[district]]
						if Vector2(source.x-x,source.z-z).length()<(9.98 if mobile else 15.8):
							wanted+=1
					for lamp in pool.lights:
						assert(not lamp.shadow_enabled)
						if lamp.visible: lit+=1
					assert(lit==wanted and lit<=(2 if mobile else 4))
					peak = maxi(peak,lit)
			pool.blackout()
			for lamp in pool.lights: assert(not lamp.visible)
		assert(peak==(2 if mobile else 4))
		print("POOL PASS mobile=",mobile," peak=",peak)
	owner.free()
	quit()
