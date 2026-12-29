extends Node
## Original short resonators. One local contact voice, footsteps and an unobtrusive loop.
const RATE := 16000
const FLOOR := [147.,413.,203.,288.]
var room := AudioStreamPlayer.new()
var step := AudioStreamPlayer.new()
var click := AudioStreamPlayer3D.new()
var strikes := []
var walked := 0.
var last := Vector3.INF

static func voice(hz: float, length: float, body: float, loop := false) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	var count := roundi(length*RATE)
	var samples := PackedByteArray()
	samples.resize(count*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(hz)
	var tap := 0.
	for j in count:
		var t := float(j)/RATE
		tap = lerpf(tap,rng.randf_range(-1.,1.),.23)
		var r := TAU*t*hz
		var value := .42*sin(r)+.18*sin(2.*r)+.08*sin(3.*r)
		if loop:
			value *= .78+.19*sin(t*TAU)
		else:
			value = (value*body+tap)*exp(-7.*t/length)*minf(t*850.,1.)
		samples.encode_s16(j*2,roundi(value*14400.))
	clip.mix_rate = RATE
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.data = samples
	if loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = count
	return clip

func setup(fixture):
	var area: int = fixture.area
	if not fixture.counter:
		room.stream = voice([50.,61.,96.,73.][area],1.,0.,true)
	room.volume_db = -39.
	if not fixture.counter: step.stream = voice(FLOOR[area],.23,.52)
	step.volume_db = -17.
	add_child(room)
	add_child(step)
	fixture.add_child(click)
	click.volume_db = -10.
	click.max_distance = 5.
	strikes = [voice(165.,.17,.78),voice(1234.,.067,.73),voice(648.,.124,.45),voice(228.,.18,.85)]
	fixture.contact = func(index):
		if DisplayServer.get_name()=="headless": return
		click.position = fixture.point(index)
		click.stream = strikes[index]
		click.play()

func move(player, inside: bool):
	if DisplayServer.get_name()=="headless": return
	if inside!=room.playing:
		if inside: room.play()
		else: room.stop()
	var pos: Vector3 = player.global_position
	var delta := last.distance_to(pos)
	last = pos
	if not inside or delta>.28 or not player.is_on_floor(): return
	walked += delta
	if walked>.84:
		walked = 0.
		step.play()

func _exit_tree():
	room.stop()
	step.stop()
	if is_instance_valid(click): click.stop()
