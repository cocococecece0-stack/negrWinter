extends "res://tools/animation_v2/fleet.gd"
## Exercise the same mounts and inputs as the existing regression. Confirm
## that the visual modifier runs, and the original wheel IK still owns wrists.
var checked := {}
var peak := 0.
var lowest := 1.

func ticks(n:int):
	await super.ticks(n)
	var scene := current_scene
	if not scene or not scene.has_node("MotionV2"): return
	var host = scene.get_node("MotionV2")
	var rig: Skeleton3D = host.body.actor.rig
	var layer = rig.get_node_or_null("FollowThrough")
	if not layer or layer.samples==0:
		print("MISSING_LAYER ",rig.get_children().map(func(x):return x.name))
		quit(2)
		return
	assert(layer.digits.size()==30)
	if host.driver.stage=="seated":
		peak=maxf(peak,layer.grip)
		if n>=hz:
			checked[host.driver.model]=layer.grip
			print("WHEEL ",host.driver.model," flex=",layer.grip," poses=",layer.samples)
			assert(layer.grip>.56)
	else:
		lowest=minf(lowest,layer.grip)

func run():
	await super.run()
	print("FINGER_PASS ",checked.size()," grip range ",lowest," to ",peak)
	if checked.size()!=8 or peak<.68 or lowest>.2:quit(2)
