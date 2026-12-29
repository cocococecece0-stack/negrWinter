extends RefCounted
## One bounded phrase per resident. Derive the phase from the actor clock so
## that a reverse visit replays the same gestures. No route root track.
const TAKES: AnimationLibrary = preload("res://assets/people_v4/gestures.tres")
const UPPER = [1,2,9,10,11,12]
var context := &""
var take := &""
var phase := 0.
var envelope := 0.
var previous := &""
var previous_phase := 0.
var fade := 0.

func _layer(pose: Array, key: StringName, at: float, amount: float):
	var clip := TAKES.get_animation(key)
	for j in UPPER:
		var q: Quaternion = pose[j]
		var target := clip.rotation_track_interpolate(j,clip.length*at).normalized()
		pose[j] = q.slerp(target,amount*(.42 if j==1 else .76))

func apply(w, pose: Array, state, sit: float, dt: float):
	var strength := (1.-smoothstep(0.,.68,w.blend))*(1.-smoothstep(0.,.22,sit))
	if state.hold:
		if previous!=&"" and fade>.001: _layer(pose,previous,previous_phase,fade*strength)
		if take!=&"" and envelope>.001: _layer(pose,take,phase,envelope*strength)
		return
	var key := &""
	var duration := 2.5

	var t := fposmod(state.elapsed,12.)
	if w.life_action!=&"":
		if w.life_action!=&"wait":
			key = w.life_action
			if key==&"adjust": duration = 5.2
			t = fposmod(state.elapsed,duration)
	elif w.speaking or w.engaged:
		if state.index%2==0 and t<duration: key=&"demur"
	elif context==&"shelter" or context==&"pier":
		key=&"hail" if context==&"shelter" else &"survey"
		t=fposmod(state.elapsed,2.5)
	elif w.busy:
		if w.outfit=="Office" or context==&"tea" or context==&"book":
			key=&"survey"
			t=fposmod(state.elapsed,2.5)
		elif t<5.2:
			key=&"adjust"
			duration=5.2
	elif context==&"signal" and t<duration:
		key=&"survey"
	if key!=take:
		if take!=&"" and envelope>.001:
			previous=take
			previous_phase=phase
			fade=envelope
		envelope=0.
		take=key
	if fade>.001:
		fade=move_toward(fade,0.,3.8*dt)
		_layer(pose,previous,previous_phase,fade*strength)
	if key!=&"":
		phase=t/duration
		var mask := smoothstep(0.,.14,phase)*(1.-smoothstep(.82,1.,phase))
		envelope=move_toward(envelope,mask,dt*3.8)
		_layer(pose,key,phase,envelope*strength)
