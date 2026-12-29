extends RefCounted
## One instance belongs to the active Pacific controller only.
var reverse := false
var orbit := Vector2.ZERO
var delay := 0.
var sound: AudioStreamPlayer
var horn_cool := 0
func cancel():
	orbit = Vector2.ZERO
	delay = 0.

func drag(delta: Vector2):
	delay = 1.15
	orbit = (orbit+delta).clamp(Vector2(-1.85,-.55),Vector2(1.85,.52))

func advance(dt: float):
	delay = maxf(0.,delay-dt)
	if delay==0.: orbit = orbit.lerp(Vector2.ZERO,1.-exp(-4.*dt))

func signal_car(car):
	if Time.get_ticks_msec()<horn_cool: return
	horn_cool = Time.get_ticks_msec()+460
	if not sound:
		var pcm := PackedByteArray()
		pcm.resize(12000)
		for i in 6000:
			var t := i/22050.
			var envelope := minf(1.,minf(i/290.,(6000-i)/700.))
			var pressure := sin(TAU*405*t)+.82*sin(TAU*509*t)+.21*sin(TAU*810*t)
			pcm.encode_s16(i*2,roundi(pressure*5900.*envelope))
		var horn := AudioStreamWAV.new()
		horn.format = AudioStreamWAV.FORMAT_16_BITS
		horn.mix_rate = 22050
		horn.data = pcm
		sound = AudioStreamPlayer.new()
		car.add_child(sound)
		sound.stream = horn
	sound.play()
