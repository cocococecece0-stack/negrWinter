extends RefCounted
## Same cursor as the existing plaza history. Keep cosmetic state local to
## this visit. No additional world events, save keys or vehicle simulation.
const FLOW = preload("res://native/aurelia_flow.gd")
var poses := PackedVector4Array()
var cues := PackedVector4Array()
var cached := 0

func _init():
	poses.resize(FLOW.HISTORY)
	cues.resize(FLOW.HISTORY)

func sample(w, flow, reverse: bool, moving: Vector4, wet: bool, dark: bool):
	var i: int = flow.cursor if reverse else posmod(flow.cursor-1,FLOW.HISTORY)
	if not reverse:
		poses[i] = Vector4(w.cycle,w.clock,w.acting.elapsed,w.blend)
		cues[i] = Vector4(w.looking,w.acting.interest,w.lag,w.work)
		cached = mini(cached+1,FLOW.HISTORY)
	elif cached>0:
		cached-=1
		var time := poses[i]
		var cue := cues[i]
		w.cycle = time.x
		w.clock = time.y
		w.acting.elapsed = time.z
		w.blend = time.w
		w.looking = cue.x
		w.acting.interest = cue.y
		w.lag = cue.z
		w.work = cue.w
		w.stride = moving.z
		w.pace = moving.y
		w.previous = INF
		if w.feet.active: w.feet.reset()
	w.acting.reversing = reverse
	w.acting.hold = reverse
	var route = flow.visit
	var visitor: bool = route and w.acting.index==FLOW.Visit.SLOT
	var sheltered: bool = visitor and route.point(moving.x).y>route.threshold+.5
	w.acting.activity.context = &"signal" if not visitor and moving.y<.05 else &""
	w.acting.exposure = float(wet and not sheltered)
	w.acting.late = dark
