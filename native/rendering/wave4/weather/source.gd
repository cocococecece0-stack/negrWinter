extends RefCounted
const Regions=preload("res://native/core/regions_v4/registry.gd")
const Geo=preload("res://native/country/geo.gd")
var service:Node
var provider:Callable
var projection:Dictionary={}
var region:="ATLAS"
var offset:=Vector3.ZERO
var revision:=-1
var reset:=false
var zone:=3
var address:=Vector3.ZERO
var pollution:=0.
var front:=""
var seed_id:=0

func bind(root:Node):
	for item in root.get_tree().get_nodes_in_group("causal_v4"):
		if item!=root and not root.is_ancestor_of(item): continue
		if not item.has_method("get_projection") or item.get("ABI")!=Regions.ABI: continue
		service=item
		if item.has_signal("rewind_finished"): item.rewind_finished.connect(_after)
		break

func _after(_id):
	reset=true

func release():
	if is_instance_valid(service) and service.has_signal("rewind_finished") and service.rewind_finished.is_connected(_after):
		service.rewind_finished.disconnect(_after)
	service=null
	provider=Callable()

func read(host,climate,eye:Vector3,period:float)->float:
	# No dependency on a projected domain that 01 has not named yet.
	# A bound callable returns a read-only dictionary from the coordinator.
	var value:Variant=provider.call() if provider.is_valid() else {}
	projection=value if value is Dictionary else {}
	var hour:=12.
	if climate:
		var c=host.districts
		var index:int=clampi(c.district,0,10)
		zone=Geo.chart(index)
		region=Regions.region(index,c.country.outside)
		offset=Geo.SHIFT[zone]
		address=Geo.address(eye,index)
		hour=7.85+24.*climate.clock.seconds/period
		seed_id=climate.state.sequence
		var distance_m:=INF
		var point:=Geo.xz(address)
		for box in Geo.CITY:
			distance_m=minf(distance_m,point.distance_to(point.clamp(box.position,box.end)))
		pollution=1.-smoothstep(110.,1200.,distance_m)
	else:
		hour=12. if host.day else 18.46
		address=eye
		pollution=.1
	var time=projection.get("hour")
	if (time is float or time is int) and is_finite(time): hour=time
	front=str(projection.get("front",""))
	seed_id=int(projection.get("seed",seed_id))
	revision=int(projection.get("revision",-1))
	return fposmod(hour,24.)
