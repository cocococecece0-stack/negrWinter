extends "res://native/tests/test_prop_contacts.gd"
## Repeat the existing support checks on interpolated, reverse samples.
func _reverse(item: Props.Item):
	assert(pool.tape.available(item),item.kind)
	assert(pool.use(item,Vector3.FORWARD,true))
	assert(not pool.use(item,Vector3.FORWARD,true))
	var moved := false
	for i in 180:
		pool.simulate(1./60.,item.centre+Vector3.UP*4.)
		_support(item)
		if not item.last_pose.is_equal_approx(item.rest): moved = true
		if not pool.tape.playing: break
	assert(moved and item.last_pose==item.rest and not pool.tape.playing,item.kind)
	assert(not pool.tape.available(item))
	print("REPLAY ",item.kind)

func _spring(item: Props.Item):
	super(item)
	_reverse(item)

func _slide(item: Props.Item):
	await super(item)
	_reverse(item)
