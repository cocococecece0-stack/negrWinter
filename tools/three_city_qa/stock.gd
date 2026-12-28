extends SceneTree
## Project the actual transformed vertices onto horizontal separating axes.
## A positive gap proves separation even for rotated, irregular stock. Ignore
## intentional contacts inside stacks (fruit in baskets, one case on another).
const Market = preload("res://native/noctis_market.gd")
const GROUPS := ["Basin","Ewer","Codices","Samples","Sacks","Casks","Cases","Wicker"]

func _initialize():
	call_deferred("_run")

func _shape(group: MultiMeshInstance3D, j: int) -> Dictionary:
	var mesh := group.multimesh.mesh
	var pose := group.multimesh.get_instance_transform(j)
	var points: PackedVector3Array = pose*mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var box := AABB(points[0],Vector3.ZERO)
	for point in points: box = box.expand(point)
	return {"box":box,"points":points}

func _gap(a: Dictionary,b: Dictionary) -> float:
	var best := -INF
	for k in 24:
		var axis := Vector3(cos(k*PI/24.),0,sin(k*PI/24.))
		var l := INF
		var r := -INF
		var x := INF
		var y := -INF
		for p in a.points:
			var u := axis.dot(p)
			l = minf(l,u)
			r = maxf(r,u)
		for p in b.points:
			var u := axis.dot(p)
			x = minf(x,u)
			y = maxf(y,u)
		best = maxf(best,maxf(x-r,l-y))
	return best

func _run():
	assert(DisplayServer.get_name()!="headless")
	var finish := Market.Kit.Finish.material()
	var conflicts := 0
	var checked := 0
	for ward in 3:
		for row in 2:
			var goods := Node3D.new()
			root.add_child(goods)
			var poses: Array[Transform3D] = []
			for j in 3: poses.append(Transform3D(Basis.IDENTITY,Vector3(8.*j,0,0)))
			Market._stock(goods,poses,ward,row)
			for tier in ["Near","."]:
				var pieces := []
				for key in GROUPS:
					if not goods.has_node(key): continue
					var group := goods.get_node(key).get_node(tier) as MultiMeshInstance3D
					assert(group.material_override==finish or group.material_override==finish.get_meta("cargo") or group.material_override==finish.get_meta("atelier"))
					for j in group.multimesh.instance_count:
						var item := _shape(group,j)
						item["name"] = key
						var box: AABB = item.box
						var stall := roundi(box.get_center().x/8.)
						item["stall"] = stall
						assert(absf(box.get_center().x-8.*stall)+box.size.x*.5<2.68)
						assert(box.end.z<2.05 and box.position.z> -2.05)
						assert(box.position.y>1.08 and box.end.y<3.1)
						for other in pieces:
							if item.name=="Cases" and other.name=="Cases": continue
							if stall!=other.stall: continue
							checked += 1
							if not box.intersects(other.box): continue
							var gap := _gap(item,other)
							if gap<=0.:
								print("Review ",ward," ",row," ",tier," ",item.name," ",other.name," gap ",gap)
								conflicts += 1
						pieces.append(item)
			goods.free()
	print("STOCK pairs=",checked," unresolved=",conflicts)
	quit(0 if checked>0 and conflicts==0 else 1)
