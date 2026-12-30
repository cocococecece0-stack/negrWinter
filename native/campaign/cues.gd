extends Node3D
## One short-range, depth-tested caption. No viewport, map overlay or light.
var tag := Label3D.new()
var player := AudioStreamPlayer.new()
var pattern := ""
var lines := {}

func _ready():
	tag.font_size=36
	tag.outline_size=8
	tag.pixel_size=.003
	tag.modulate=Color("ffe6b1")
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	tag.visibility_range_end=19.
	tag.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tag.hide()
	add_child(tag)
	add_child(player)
	player.volume_db=-13.
	player.process_mode=Node.PROCESS_MODE_PAUSABLE

func show_at(at: Vector3, caption: String):
	tag.modulate=Color("ffe6b1")
	tag.global_position=at
	tag.text=caption
	tag.visible=not caption.is_empty()

# Original, brief percussive motifs. Zero is an actual rest before the low reply.
func play(key: String):
	var sequence: Array = {"miss":[310,196],"paper":[263],"dot":[554],"long":[440,440,440],"spool":[831,831],"under":[415,0,311],"breach":[831,831],
		"listen":[587,415],"beacon":[466,466],"water":[147,110],
		"empty":[0,0,0,110],"knock_back":[831],"goodbye":[831],"again":[831,622],"answer":[330,440,554]}.get(key,[])
	if sequence.is_empty(): return
	pattern=key
	if AudioServer.get_driver_name()=="Dummy": return
	if not lines.has(key):
		var data := PackedByteArray()
		var count := 4000
		data.resize(count*2*sequence.size())
		for j in sequence.size():
			var frequency := float(sequence[j])
			for i in count:
				var t := i/16000.
				var gain := minf(1.,t*240.)*exp(-23.*t)
				var phase := TAU*frequency*t
				var v := sin(phase)+.33*sin(phase*2.71)
				data.encode_s16((j*count+i)*2,int(gain*19000*v))
		var wave := AudioStreamWAV.new()
		wave.format=AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate=16000
		wave.data=data
		lines[key]=wave
	player.stream=lines[key]
	player.play()
