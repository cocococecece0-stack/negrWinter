extends RefCounted
## Short-lived motion samples belong to the streamed item, not a save slot.
## Replaying never wakes a rigid body or applies an impulse.
const CAP := 12
const FRAMES := 40
const STEP := 1./15.
var tracks := {}
var playing
var cursor := 0.

class Tape:
	var poses: Array[Transform3D] = []
	var head := 0
	var count := 0
	var elapsed := 0.
	var idle := 0.
	func _init():
		poses.resize(FRAMES)
	func append(pose: Transform3D):
		poses[head] = pose
		head = (head+1)%FRAMES
		count = mini(count+1,FRAMES)
	func back(i: int) -> Transform3D:
		return poses[posmod(head-1-i,FRAMES)]

func begin(item):
	for other in tracks:
		if other==playing: continue
		if tracks.size()<CAP or tracks.has(item): break
		tracks.erase(other)
		break
	var tape := Tape.new()
	tape.append(item.rest)
	tracks[item] = tape

func sample(item, dt: float, done: bool):
	var tape: Tape = tracks.get(item)
	if not tape: return
	tape.elapsed += dt
	if tape.elapsed>=STEP or done:
		tape.elapsed = fmod(tape.elapsed,STEP)
		tape.append(item.last_pose)
	if done: tape.idle = 6.

func available(item) -> bool:
	return not playing and tracks.has(item) and tracks[item].count>1

func start(pool, item) -> bool:
	if not available(item): return false
	for i in pool.active.size():
		if pool.active[i].item==item:
			pool._sleep(i)
			break
	pool.resting.erase(item)
	playing = item
	tracks[item].append(item.last_pose)
	cursor = 0.
	return true

func forget(item):
	if playing==item:
		item.write(item.rest)
		playing = null
	tracks.erase(item)

func clear():
	if playing: forget(playing)
	tracks.clear()

func advance(dt: float):
	var expired
	for item in tracks:
		var tape: Tape = tracks[item]
		if tape.idle>0. and item!=playing:
			tape.idle -= dt
			if tape.idle<=0.:
				expired = item
				break
	if expired: tracks.erase(expired)
	if not playing: return
	var tape: Tape = tracks[playing]
	cursor += dt/STEP*1.65
	var i := floori(cursor)
	if i>=tape.count-1:
		forget(playing)
		return
	var a := tape.back(i)
	var b := tape.back(i+1)
	var pose := a.interpolate_with(b,cursor-i)
	if playing.kind=="ServiceLeaf":
		pose.origin = playing.pivot-pose.basis*(playing.rest.affine_inverse()*playing.pivot)
	elif playing.kind!="Pendant":
		pose.origin.y += (playing.rest*playing.box).position.y-(pose*playing.box).position.y
	playing.write(pose)
