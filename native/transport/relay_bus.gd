extends Node
## One coach shared with service.gd. Entry and arrival follow the physical
## lanes. The inter-district interval uses the same sector transfer as Atlas.
const Street=preload("garage/street.gd")
const HALF=6.25
const TOTAL=2.*HALF
const LOCK=2.75
const DOOR=1.38
const NORTH_X=-12.
var fleet
var origin: int=-1
var destination: int=-1
var riding:=false
var transfer:=false
var elapsed:=0.
var entry: Vector3
var previous:=0.
var shoulder:=false
var cabin: Mesh
var curtain: ColorRect
var aperture:=0.
var city
var waiting:=false

func install(owner_city,traffic):
	city=owner_city
	fleet=traffic
	name="RelayBus"
	set_physics_process(false)

func curb(zone: int) -> Vector3:
	if zone==0: return Vector3(NORTH_X,.9,91.)
	var p: Vector3=city.point(zone)+city.STOPS[zone]
	p.x=city.point(zone).x+signf(city.STOPS[zone].x)*9.1
	p.y=.9
	return p

func nearby() -> bool:
	if not city.active or city.district<0 or city.district>=8: return false
	var delta: Vector3=city.scene.player.position-curb(city.district)
	# The collection sphere overlaps the boarding strip at several stops.
	# A fresh relay owns the map until the player steps onto the actual curb.
	if city.seconds>0. and (city.signals & (1<<city.district))!=0 and Vector2(delta.x,delta.z).length()>.35:
		if city.scene.player.position.distance_to(city.relay(city.district))<2.1: return false
	return absf(delta.y)<1.2 and absf(delta.x)<1.55 and absf(delta.z)<3.25

func request(zone: int) -> bool:
	if riding or zone<0 or zone>=8 or not nearby(): return false
	if waiting:
		waiting=false
		if zone==destination or zone==city.district: return true
	if zone==city.district: return false
	origin=city.district
	destination=zone
	waiting=true
	return true

func station_tick():
	if not waiting: return
	if not nearby() or origin!=city.district:
		waiting=false
		return
	if city.scene.transit.opened or fleet.district!=origin or fleet.served or fleet.wait<=0.: return
	var p: Vector3=city.scene.player.position
	var at: Vector3=fleet.coach.to_local(p)
	if at.x> -1.76 or absf(at.z-DOOR)>3.35: return
	launch(origin,destination,p,0.)

func launch(a: int,b: int,at: Vector3,t: float):
	origin=a
	destination=b
	elapsed=t
	entry=at
	waiting=false
	riding=true
	var player=city.scene.player
	shoulder=player.shoulder!=null and player.shoulder.enabled
	if shoulder: player.shoulder.toggle()
	player.viewmodel.visible=false
	player.velocity=Vector3.ZERO
	player.set_physics_process(false)
	player.camera.rotation=Vector3.ZERO
	if not curtain:
		var layer:=CanvasLayer.new()
		layer.layer=2
		add_child(layer)
		curtain=ColorRect.new()
		curtain.mouse_filter=Control.MOUSE_FILTER_IGNORE
		layer.add_child(curtain)
		curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.show()
	cabin=Street.mesh("coach","boarding")
	_attach(city.district)
	previous=_distance()
	_pose(0.)
	city.journey.start(self,"relay_bus",entry,a,b)
	set_physics_process(true)

func _attach(zone: int):
	fleet._hide()
	fleet.district=zone
	fleet.position=city.point(zone)+Vector3.BACK*(100. if zone==0 else 0.)
	fleet._dispatch(city,zone)
	if fleet.vans.is_empty(): fleet.build()
	if fleet.vans.size()==1:
		fleet.vans.append(fleet.coach)
		fleet.voices.append(fleet.coach.sound)
		fleet.hulls.append(fleet.coach.hull)
	fleet.vans[1]=fleet.coach if zone==0 else fleet.wagon
	fleet.voices[1]=fleet.vans[1].sound
	fleet.hulls[1]=fleet.vans[1].hull
	fleet.visible=true
	fleet.station=[-53.,68.]
	fleet.speed=[0.,0.]
	fleet.coach.visible=true
	fleet.coach.hull.collision_layer=0
	fleet.coach.mesh=cabin
	fleet.coach.shader.set_shader_parameter("inside",true)
	city.scene.player.rotation.y=fleet.coach.rotation.y+PI

func _distance() -> float:
	# 9 m acceleration and braking on opposite ends of the sector link.
	var edge:=minf(elapsed,TOTAL-elapsed)
	var t:=clampf((edge-LOCK)/(HALF-LOCK),0.,1.)
	return (9. if elapsed<HALF else -9.)*t*t

func _pose(dt: float):
	var bus=fleet.coach
	var player=city.scene.player
	var dist:=_distance()
	var north: bool=city.district==0
	var stop:=Vector3(NORTH_X+DOOR,-.085,-fleet.ALIGN) if north else Vector3(fleet.lane,-.085,fleet.stop)
	bus.position=stop+bus.basis.z*dist
	var edge:=minf(elapsed,TOTAL-elapsed)
	var step:=dist-previous
	previous=dist
	bus.odometer=fposmod(bus.odometer+step/bus.radius,TAU)
	bus.shader.set_shader_parameter("roll",bus.odometer)
	bus.shader.set_shader_parameter("braking",float(elapsed>HALF or edge<LOCK))
	var open:=1.-smoothstep(2.22,LOCK,edge)
	if elapsed>=HALF: open*=smoothstep(.0,.45,edge)
	aperture=open
	bus.shader.set_shader_parameter("slide",open)
	if dt>0.: bus.sound.road(bus,absf(step)/dt,elapsed>HALF,false,dt)
	var start:=entry if elapsed<HALF else curb(destination)
	var p:=start.lerp(bus.to_global(Vector3(-1.83,.99,DOOR)),smoothstep(.02,.84,edge))
	p=p.lerp(bus.to_global(Vector3(-.64,1.41,DOOR)),smoothstep(.84,1.44,edge))
	p=p.lerp(bus.to_global(Vector3(-.36,1.53,.61)),smoothstep(1.44,1.87,edge))
	player.global_position=p.lerp(bus.to_global(Vector3(-.71,1.397,.34)),smoothstep(1.87,2.22,edge))
	curtain.color=Color(.021,.03,.052,1.-smoothstep(.04,.46,absf(elapsed-HALF)))

func _physics_process(dt: float):
	if not riding: return
	var prev:=elapsed
	elapsed=clampf(elapsed+city.journey.delta_for(self,dt),HALF if prev>=HALF else 0.,TOTAL)
	if prev<HALF and elapsed>=HALF:
		transfer=true
		var changed: bool=city.travel(destination)
		transfer=false
		if not changed:
			destination=origin
			elapsed=TOTAL
		_attach(destination)
		previous=-9.
		city.journey.ticket.city=destination
	_pose(dt)
	if elapsed<TOTAL: return
	riding=false
	set_physics_process(false)
	curtain.hide()
	fleet.coach.mesh=fleet.coach.near
	fleet.coach.shader.set_shader_parameter("inside",false)
	fleet.coach.shader.set_shader_parameter("slide",0.)
	cabin=null
	fleet.cursor=fleet.stop
	if destination==0: fleet.station[1]=NORTH_X+DOOR
	fleet.served=true
	fleet.wait=0.
	var player=city.scene.player
	player.velocity=Vector3.ZERO
	player.set_physics_process(true)
	player.viewmodel.visible=true
	if shoulder: player.shoulder.toggle()
	player.look_at(city.relay(destination)+Vector3.UP)
	player.camera.rotation=Vector3.ZERO
