extends SceneTree
const N=preload("res://native/interface/navigation.gd")
const R=preload("res://native/mobile/radar.gd")
func _initialize():
	for city in 3:
		var graph:=N.street(city)
		var pts:PackedVector2Array=graph.get_point_path(0,graph.get_point_count()-1)
		assert(pts.size()>5)
		for id in graph.get_point_ids():
			var p:=graph.get_point_position(id)
			for next in graph.get_point_connections(id):
				var q:=graph.get_point_position(next)
				assert(is_equal_approx(p.x,q.x) or is_equal_approx(p.y,q.y))
				if city==2 and p.y*q.y<0: assert(is_equal_approx(fposmod(p.x,100),0.))
		var r:=R.new()
		r.eye=[Vector2(0,14),Vector2(8000,10),Vector2(12000,-300)][city]
		r.target=[Vector2(4000,4000),Vector2(8700,-700),Vector2(12000,300)][city]
		r.pin=r.target
		N.intercity(r,city,r.target)
		assert(r.route.size()>4 and r.route[-1].distance_to(r.target)<1)
		print("ROAD ",city," nodes ",graph.get_point_count()," path ",r.route.size())
	assert(N.approach(2,Vector2(12000,17),Vector2(12017,0)).is_empty())
	var guide:=N.new()
	var field=preload("res://native/mobile/field_map.gd").new()
	field.region=9
	field.eye=Vector2(12000,32)
	guide.method=1
	assert(guide.connection(field,null,Vector2(12008,-300))==Vector2(12004.6,32))
	guide.method=2
	assert(guide.connection(field,null,Vector2(12026,-21))==Vector2(12026,12))
	print("PASS global sectors, both banks, ferry and express boarding")
	quit()
