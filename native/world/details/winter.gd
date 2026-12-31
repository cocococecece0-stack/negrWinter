extends RefCounted
const K = preload("kit.gd")

static func dress(k: K, id: String, city):
	k.configure(id,0,["winter","contact"])
	if id=="north":
		# Rear board of M10, facing the crossing. Stay off the entry and
		# the 1.52 m travel of each room's sliding leaf.
		k.plaque(0,K.pose(Vector3(-10.59,1.762,26.679),PI),1.731,.956)
		k.put("Waiting",K.pose(Vector3(-13.87,-.091,37.86),PI*.5),74.)
		k.put("Waiting",K.pose(Vector3(14.2,-.091,57.12),-PI*.5),74.)
		k.put("SnowHood",K.pose(Vector3(-15.,-.09,8.838)))
		# A separate selling window on the service return, not the door.
		var oven_pose:=K.pose(Vector3(10.675,-.09,-4.),-PI*.5)
		k.shop("Oven",oven_pose,1)
		var ref_art=preload("res://native/morozov_reference/north_detail.gd")
		ref_art.exterior(k,oven_pose,city.scene.world)
		ref_art.street_wires(k)
		# The original workshop text stays on its lintel.
		k.put("SnowHood",K.pose(Vector3(15.,-.09,8.872)))
		var niche:=K.pose(Vector3(12.12,-.09,-.014))
		k.put("Teller",niche,61.,19.)
		k.plaque(3,niche.translated_local(Vector3(0,1.993,.662)),1.166,.363)
		var tile: Node3D = city.tiles.get(Vector2i.ZERO)
		if tile:
			var block := tile.get_node_or_null("Severny14") as Node3D
			if block:
				k.plaque(14,block.transform.translated_local(Vector3(-1.57,2.03,.414)),.522,.405)
	else:
		# Continuous insulated returns along the service wall, with real
		# breaks at the forecourt, cross aisle and loading gate.
		for z in [29.,71.,129.]:
			for j in 4:
				k.put("Boiler",K.pose(Vector3(2014.56,-.091,z+(j-1.5)*4.),PI*.5),163.,27.)
			for end in [-1.,1.]:
				k.put("Riser",K.pose(Vector3(2014.56,-.091,z+8.*end),-end*PI*.5),127.)
		k.put("ServiceBoard",K.pose(Vector3(2011.82,-.091,113.08),PI),81.)
		k.plaque(2,K.pose(Vector3(2011.82,1.448,112.821),PI),2.294,.939)
	preload("edges.gd").course(k,id)
	k.flush()
