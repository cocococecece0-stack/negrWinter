extends Node3D
## Optional child of the Tide entry only. Fit alternate extant pillar pairs.
func _ready():
	var host = get_parent()
	if host and "city" in host:
		position=host.city.sites[1]
		var grade:=preload("res://native/country/uplands.gd").grade.bind(host.city)
		if host.city.is_node_ready(): grade.call()
		else: host.city.ready.connect(grade,CONNECT_ONE_SHOT)
	var k := preload("kit.gd").new()
	add_child(k)
	k.configure("Ribs",3,["tower"])
	for i in [3,6,9,12,15,18,21]:
		var a: float = (i+.5)*TAU/24.
		k.put("ForgeRib",k.pose(Vector3(sin(a),0,cos(a))*37.*cos(PI/24.),a),258.,45.)
	k.flush()
	facings.name="ForgeFacings"
	add_child(facings)
	for spec in preload("res://native/world/wave4/anchors.gd").forge(Vector3.ZERO):
		requested[spec.zone_id]=spec

var facings:=preload("res://native/world/wave4/appearance.gd").new()
var requested:={}
var remaining:=0.
func _process(delta:float):
	remaining-=delta
	if remaining>0.: return
	remaining=.2
	var host=get_parent()
	var eye:Vector3=host.hero.global_position
	facings.reconcile(requested if eye.distance_to(global_position)<248. else {},eye,3)
