extends RefCounted
## Attach to the real ferry room, not to every glazed podium. Positive
## local Z faces out. No facade at the public doors or across the gangway.
const Plan = preload("res://native/horizon/parcel.gd")
const BENTS := [-32.,-9.,17.,42.]

static func fit(kit, body: Node3D, view):
	if body.position.x==12000.:
		for z: float in BENTS:
			if body.position.z==0. and absf(z)<20.: continue
			kit.place(body,"GuideBent",Transform3D(Basis.IDENTITY,Vector3(8.,-.09,z)),153.)
	var port = body.get_node_or_null("Port")
	if not port: return
	if kit.showroom.get_shader_parameter("hall_rooms")==null:
		kit.showroom.set_shader_parameter("hall_rooms",view.trim.get_shader_parameter("rooms"))
	var bank: float = port.bank
	var rear := Transform3D(Basis(Vector3.UP,PI if bank<0. else 0.),Vector3(port.position.x,-.09,45.*bank))
	_run(kit,body,rear,26.,port.index)
	for s: float in [-1.,1.]:
		var side := Transform3D(Basis(Vector3.UP,s*PI*.5),Vector3(port.position.x+13.*s,-.09,35.*bank))
		if s<0. or body.has_meta("bund"):
			# The lock's custom BundHouse shell omits the service spine.
			_run(kit,body,side,20.,port.index+int(s>0.))
			continue
		var plot: Plan.Lot = body.get_meta("parcels")[1+2*int(bank>0.)]
		var half := (2.8+plot.style%3)*.5
		var axis := -4. if plot.style%2==0 else 4.
		var left := axis-half+10.
		var right := 10.-axis-half
		_run(kit,body,side.translated_local(Vector3(.5*left-10.,0,0)),left,port.index)
		_run(kit,body,side.translated_local(Vector3(10.-.5*right,0,0)),right,port.index+1)

static func _run(kit, body: Node3D, frame: Transform3D, length_m: float, hand: int):
	var count := maxi(1,roundi(length_m/3.25))
	var pitch := length_m/count
	for i in count:
		var bay := frame.translated_local(Vector3((i+.5)*pitch-length_m*.5,0,0))
		var style := "CustomsFan" if (i==0 or i==count-1)==(hand%2==0) else "GuildScreen"
		kit.place(body,style,bay.scaled_local(Vector3(pitch/3.25,1.,1.)),193.)
