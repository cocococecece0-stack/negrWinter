extends SceneTree
const F=preload("res://native/world/wave4/frontages.gd")
const W=F.W
func _initialize():
	var stats:={}
	for rect:Rect2i in W.CADASTRE:
		for x in range(rect.position.x,rect.end.x):
			for z in range(rect.position.y,rect.end.y):
				var k:=Vector2i(x,z)
				var style:=W.profile(k)
				if not stats.has(style): stats[style]={"lots":0,"orders":0,"kits":{}}
				var row:Dictionary=stats[style]
				for r in W.cell(k):
					var pieces:=F.orders(r,style)
					row.lots+=int(not pieces.is_empty())
					for piece in pieces:
						var pose:Transform3D=piece[1]
						assert(pose.is_finite() and pose.basis.determinant()>0.)
						assert(pose.origin.y>3. and absf(pose.origin.x)<50. and absf(pose.origin.z)<50.)
						row.orders+=1
						row.kits[piece[0]]=row.kits.get(piece[0],0)+1
	assert(stats.size()==18)
	for s in stats: assert(stats[s].lots>0)
	print("SURVEY ",JSON.stringify(stats))
	quit()
