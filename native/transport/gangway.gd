extends RefCounted
## A hinged lip on each open end bridges the gap from deck to quay.
static func fit(port):
	for side: float in [-1.,1.]:
		var leaf := Node3D.new()
		leaf.position = Vector3(0,-.09,side*2.18)
		port.boat.add_child(leaf)
		var tread := [[Vector3(0,-.025,side*.70),Vector3(1.66,.082,1.40),port.DARK,3]]
		for edge: float in [-1.,1.]:
			tread.append([Vector3(.79*edge,.022,side*.7),Vector3(.071,.074,1.40),port.BRASS,3])
		for k in 8:
			tread.append([Vector3(0,.022,side*(.1+k*.17)),Vector3(1.44,.014,.034),port.IVORY,3])
		port.city._batch(leaf,tread,port.city.basic)
		var batch := leaf.get_child(0) as MultiMeshInstance3D
		batch.visibility_range_end = 27.
		batch.visibility_range_end_margin = 2.
		var cabin := preload("carriage.gd")
		cabin._box(cabin._body(leaf,"Tread"),Vector3(0,-.025,side*.7),Vector3(1.66,.082,1.4))
		port.ramps.append(leaf)
	pose(port,0.)

static func pose(port, time: float):
	var lift := preload("res://native/transport/passage.gd").ramp(time)
	var dock: float = port.from_side if time<port.DURATION*.5 else -port.from_side
	for leaf in port.ramps:
		var side := signf(leaf.position.z)
		var angle := lerpf(.047,PI*.5,lift) if side==dock else PI*.5
		leaf.rotation.x = -side*angle
