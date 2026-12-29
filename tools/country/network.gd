extends SceneTree
const Map=preload("res://native/country/path.gd")
const G=preload("res://native/country/geo.gd")
var signals:=255
func canal_open(): return signals==255
func noctis_open(): return signals==255
func _initialize(): call_deferred("go")
func go():
	var region:=Map.new()
	region.build(self)
	var graph:=region.graph
	var source:=graph.get_closest_point(Vector2(-2000,6000))
	for i in 11:
		var town:=G.xz(G.tracks[i][-1])
		var route:=graph.get_point_path(source,graph.get_closest_point(town))
		assert(route.size()>1,str(i))
		for j in range(1,route.size()): assert(route[j].distance_to(route[j-1])<101.)
		print("GPS ",i," ",route.size()," nodes ",route[-1])
	signals=0
	region.build(self)
	assert(region.graph.get_closest_point(Vector2(6000,3033))>=0)
	assert(region.graph.get_point_position(region.graph.get_closest_point(Vector2(6000,3033))).x<=5950)
	print("GRAPH PASS")
	quit()
