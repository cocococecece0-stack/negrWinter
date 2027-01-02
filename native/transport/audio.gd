extends RefCounted
## Voices are allocated only within earshot. Each emitter belongs to the
## moving object. No global bus, static player pool or per-frame node churn.
const Lifetime = preload("res://native/cinematics_v2/voice_lifetime.gd")
# Reshape the existing loop only for known drivable chassis. NPC routes
# retain the stock pitch and the electric profile still has no combustion loop.
const TONE={"saloon":.93,"courier":.78,"porter":.84,"swiftlet":1.16,"country":.87,"livery":.96}
var motor: AudioStreamPlayer3D
var contact: AudioStreamPlayer3D
var effect: AudioStreamPlayer3D
var last_brake := false
var gate_moving := false
var cooldown := 0.
var until_mix := 0.
var active := false

func _voice(body: Node3D, clip: String) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = preload("res://native/core/packs/district.gd").door() if clip=="door" else load("res://assets/transport/%s.ogg"%clip)
	voice.unit_size = 4.
	voice.max_distance = 44.
	voice.attenuation_filter_cutoff_hz = 6200.
	# Route through the existing PR133 effects control when mounted.
	if AudioServer.get_bus_index(&"SFX") >= 0: voice.bus = &"SFX"
	Lifetime.track(body.get_tree())
	voice.tree_exiting.connect(Lifetime.release.bind(voice), CONNECT_ONE_SHOT)
	body.add_child(voice)
	return voice

func silence():
	if not active: return
	active = false
	until_mix = 0.
	if motor and motor.playing: motor.stop()
	if contact and contact.playing: contact.stop()
	if effect and effect.playing: effect.stop()
	last_brake = false
	gate_moving = false

func _audible(body: Node3D) -> bool:
	var viewport := body.get_viewport()
	if viewport.disable_3d: return false
	var camera := viewport.get_camera_3d()
	return camera!=null and camera.global_position.distance_squared_to(body.global_position)<44.*44.

func road(body: Node3D, speed: float, brake: bool, wet: bool, dt: float, electric := false):
	# Follow the actual node each tick, but update mixer parameters at
	# 20 Hz. Brake onset bypasses the throttle to keep the transient.
	cooldown = maxf(0.,cooldown-dt)
	until_mix -= dt
	if until_mix>.00001 and brake==last_brake: return
	until_mix = .05
	if not _audible(body):
		silence()
		return
	active = true
	var load_factor := clampf(absf(speed)/24.,0.,1.)
	if electric:
		if motor and motor.playing: motor.stop()
	else:
		if not motor: motor = _voice(body,"motor")
		var tone:float=TONE.get(body.spec.get("key",""),1.) if "spec" in body and body.spec is Dictionary else 1.
		motor.pitch_scale = tone*(.69+load_factor*.95)
		motor.volume_db = -22.+load_factor*6.
		if not motor.playing: motor.play()
	if absf(speed)>1.:
		if not contact: contact = _voice(body,"tyre")
		contact.volume_db = -30.+load_factor*13.+(4. if wet else 0.)
		var pitch:=.67+load_factor
		if "road_contact" in body:
			match body.road_contact:
				preload("handling.gd").Road.SNOW: pitch*=.71
				preload("handling.gd").Road.ICE: pitch*=1.12
		contact.pitch_scale = pitch
		if not contact.playing: contact.play()
	elif contact and contact.playing: contact.stop()
	if brake and not last_brake and absf(speed)>3. and cooldown<=0.:
		if not effect: effect = _voice(body,"air")
		effect.volume_db = -20.
		effect.play()
		cooldown = .8
	last_brake = brake

func carriage(body: Node3D, speed: float, gate: float):
	if not _audible(body):
		silence()
		return
	active = true
	if absf(speed)>.25:
		if not motor: motor = _voice(body,"rail")
		motor.pitch_scale = .68+minf(absf(speed)*.019,1.25)
		motor.volume_db = -26.+minf(absf(speed)*.5,10.)
		if not motor.playing: motor.play()
	elif motor and motor.playing: motor.stop()
	var moving := gate>.001 and gate<.999
	if moving and not gate_moving:
		if not effect: effect = _voice(body,"door")
		effect.volume_db = -16.
		effect.play()
	gate_moving = moving

# Either a wooden lift mechanism or water alongside a ferry. One loop
# follows actual speed, one short latch transient follows each sweep.
func mechanism(body: Node3D, clip: String, speed: float, gate: float):
	if not _audible(body):
		silence()
		return
	active = true
	if speed>.08:
		if not motor: motor = _voice(body,clip)
		var drive := minf(speed*.126,1.)
		motor.pitch_scale = .71+.38*drive
		motor.volume_db = -31.+10.*drive
		if not motor.playing: motor.play()
	elif motor and motor.playing: motor.stop()
	var sweeping := gate>.001 and gate<.999
	if sweeping and not gate_moving:
		if not effect: effect = _voice(body,"door")
		effect.pitch_scale = .68
		effect.volume_db = -22.
		effect.play()
	gate_moving = sweeping
