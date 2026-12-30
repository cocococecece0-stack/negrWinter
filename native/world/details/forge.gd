extends Node3D
## Optional child of the Tide entry only. Fit alternate extant pillar pairs.
func _ready():
	var host = get_parent()
	if host and "city" in host: position=host.city.sites[1]
	var k := preload("kit.gd").new()
	add_child(k)
	k.configure("Ribs",3,["tower"])
	for i in [3,6,9,12,15,18,21]:
		var a: float = (i+.5)*TAU/24.
		k.put("ForgeRib",k.pose(Vector3(sin(a),0,cos(a))*37.*cos(PI/24.),a),258.,45.)
	k.flush()
