extends RefCounted
const K=preload("kit.gd")
const Plan=preload("res://native/horizon/parcel.gd")
static func dress(k: K, id: String):
	k.configure(id,1,["exchange","contact"])
	var cafe_tables:=[]
	if id=="pier":
		# West quay. Breaks at the two street mouths leave the existing
		# crossing and drop to the shore open.
		for j in 37:
			var z := 250.+4.*j
			if absf(wrapf(z,-50.,50.))<10.: continue
			k.put("Granite",K.pose(Vector3(6950.78,-.091,z),PI*.5),234.,32.)
			if j%4==1: k.put("Capstan",K.pose(Vector3(6951.851,-.091,z-.53)),127.)
		for z in [263.,339.,371.]:
			k.put("Bistro",K.pose(Vector3(6958.23,-.091,z),PI*.5),67.)
		k.put("Rack",K.pose(Vector3(6958.07,-.091,318.),PI*.5),89.)
	else:
		# Dimension the bay from Cafe Copper, south-west lot of tile 84.
		var lot = Plan.survey(Vector2i(84,0))[1]
		var centre: Vector3 = lot.base+Vector3(8400,-.091,0)
		var wall: Vector3 = centre+Vector3.FORWARD*(lot.extent.z*.5-2.2)
		k.shop("Coffee",K.pose(wall+Vector3(-7.,0,2.327),PI),4,true)
		for dx in [-13.86,12.92]:
			var outside:=centre+Vector3(dx,0,-6.67)
			cafe_tables.append(outside)
			k.put("Bistro",K.pose(outside,PI*.5),69.)
			cafe_tables.append(centre+Vector3(dx,0,-3.46))
			k.put("Bistro",K.pose(centre+Vector3(dx,0,-3.46),1.24),69.)
		for x in [8329.,8429.]:
			k.put("Rack",K.pose(Vector3(x,-.091,12.74)),89.)
		k.put("Capstan",K.pose(Vector3(8350.,-.091,12.5)),66.)
	preload("edges.gd").course(k,id)
	k.flush()
	# This decoration is leased by the same streamed sector. The public
	# route, interaction IDs, destructible lamps and world chart are untouched.
	preload("res://native/aurelia_art/promenade.gd").dress(k,id,cafe_tables)
	if id=="pier": preload("res://native/world/streets/landing.gd").install(k)
