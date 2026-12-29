extends SceneTree
const G=preload("res://native/country/geo.gd")
func _initialize():
	G.prepare()
	assert(G.tracks.size()==13)
	var length:=0.
	for i in 4:
		var q:Vector2=G.CITY[i].get_center()
		for side in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var p:Vector2=q+side*G.CITY[i].size*.5
			assert(absf(G.height(p)-G.SHIFT[i].y)<.31)
		assert(G.inside(q)==i)
		for j in 4: assert(i==j or not G.CITY[i].intersects(G.CITY[j]))
	for i in G.tracks.size():
		var p:=G.tracks[i]
		var grade:=0.
		for j in range(1,p.size()):
			var ds:=p[j].distance_to(p[j-1])
			assert(ds>0. and ds<8.)
			length+=ds
			grade=maxf(grade,absf(p[j].y-p[j-1].y)/ds)
			assert(G.WORLD.has_point(G.xz(p[j])))
		assert(grade<(.22 if i>=6 else .17))
		print(i," ",G.LANDMARKS[i]," grade ",snappedf(grade,.001)," end ",p[-1])
	var mid:=G.xz(G.tracks[0][G.tracks[0].size()/2])
	assert(G.height(mid)<G.SEA and G.surface(mid)>G.SEA)
	print("BASIN PASS ",length," m, ",G.bins.size()," sectors")
	quit()
