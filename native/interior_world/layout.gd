extends RefCounted
## All returned poses are floor contacts. +Z is the aisle in front of the drawer.
const MOROZOV := ["flat01","flat02","shop","workshop"]
const FINISH := [Color("fff5df"),Color("cfddeb"),Color("ffe3c6"),Color("c4dacf")]

static func room(key: String, city: int, variant: int, at: Vector3, yaw: float, inside: bool) -> Dictionary:
	return {"key":key,"city":city,"variant":variant,"pose":Transform3D(Basis(Vector3.UP,yaw),at),
		"inside":inside,"shade":FINISH[posmod(variant+city,4)]}

# Small exhibits on the actual merchant and fitter worktops. The host owns the
# counter, supports, light and collision. Only the inspected piece streams here.
static func sample(key: String, city: int, index: int, at: Vector3, yaw: float) -> Dictionary:
	var result := room(key,city,0,at,yaw,true)
	result.sample = index
	return result

static func locate(demo, p: Vector3) -> Dictionary:
	var city = demo.districts
	if city and city.night_city:
		var tower = city.night_city.tower
		if is_instance_valid(tower) and tower.is_inside_tree() and p.y>30.:
			var q: Vector3 = tower.to_local(p)
			var level := ""
			var anchor := Vector3.ZERO
			for name in ["archive","dome","crown"]:
				var center: Vector3 = {"archive":tower.ARCHIVE,"dome":tower.DOME,"crown":tower.ROOF}[name]
				var delta := (q-center).abs()
				if delta.x<13. and delta.y<4. and delta.z<14.:
					level=name
					anchor=center
					break
			if level.is_empty(): return {}
			var hall := room("noctis/"+level,3,0,tower.to_global(anchor+Vector3.DOWN*.1),0.,true)
			hall.upper=level
			return hall
		var i := roundi((p.x-16000.)/100.)
		if i<0 or i>2: return {}
		var base := Vector3(16000.+i*100.,0,0)
		var q := p-base
		if absf(q.x)>11.35 and absf(q.x)<18. and q.y<3.:
			var j := roundi((q.z-78.)/8.)
			if j<0 or j>2: return {}
			var side := signf(q.x)
			var stock := [[4,3,9],[8,3,8],[9,4,9]]
			var at := Vector3(17.19*side,1.086,78.+j*8.+side*.61)
			return sample("noctis/%d/market_%d_%d"%[i,side,j],3,stock[i][j],base+at,-side*PI*.5)
		if absf(q.x)>11.35 or q.y>7.7 or q.z>97.74 or q.z<78.15: return {}
		return room("noctis/%d"%i,3,i,base+Vector3(3.9,-.1,81.15),0.,q.z>80.)
	if city and (city.aurelia or city.xinhai):
		var tile = city.tiles.get(Vector2i(roundi(p.x/100.),roundi(p.z/100.)))
		if not tile or p.y>4.7: return {}
		if city.xinhai:
			if tile.has_node("GantryWalk"):
				var q: Vector3 = tile.to_local(p)
				var side := signf(q.z)
				var at := Vector3(-20.-side*4.16,.901,side*5.64)
				if side!=0. and q.distance_squared_to(at)<17.:
					return sample("xinhai/yard_%d"%side,2,7,tile.to_global(at),PI if side>0. else 0.)
			if tile.has_node("BambooWalk"):
				var local: Vector3 = tile.to_local(p)-Vector3(-20,0,0)
				if absf(local.x)<7.4 and absf(local.z)<7.4:
					return room("xinhai/tea",2,1,tile.to_global(Vector3(-20,-.09,-2.16)),PI,absf(local.x)<6.6)
			var port = tile.get_node_or_null("Port")
			if not port: return {}
			var q: Vector3 = port.to_local(p)
			var z: float = q.z*port.bank
			if absf(q.x)>12.55 or z<23.65 or z>44.6 or (z<25.4 and absf(q.x)>2.): return {}
			var at: Vector3 = port.to_global(Vector3(2.4,-.09,43.75*port.bank))
			return room("xinhai/%d"%port.index,2,port.index,at,PI if port.bank>0 else 0.,z>25.4)
		var venue = tile.get_node_or_null("Venue")
		if venue:
			var q: Vector3 = venue.to_local(p)
			var inside: bool = q.z>venue.front-.1
			if absf(q.x)<venue.half_width and q.z<venue.back and q.z>venue.front-5. and (inside or venue.aperture>.03):
				var at := Vector3(0,-.07,venue.back-.7)
				if venue.district==1: at = Vector3(-2.98,-.07,venue.front+1.12)
				return room("aurelia/%d"%venue.district,1,venue.district,venue.to_global(at),0. if venue.district==1 else PI,inside)
		var gallery = tile.get_node_or_null("Gallery")
		if gallery:
			var q: Vector3 = gallery.to_local(p)
			var back: float = gallery.title.position.z+.32
			if absf(q.x)<8. and q.z<back and q.z>-back-4.:
				var side := 1. if gallery.save_key.hash()%2 else -1.
				var lease := room("aurelia/"+gallery.save_key,1,4+posmod(gallery.save_key.hash(),4),
					gallery.to_global(Vector3(side*4.65,-.07,-back+1.1)),0.,q.z>-back)
				var center: Vector3 = tile.global_position-Vector3(8000,0,0)
				lease.side = side
				lease.district = int(center.x>=200.)+2*int(center.z>=200.)
				return lease
		return {}
	if absf(p.x)<1.55 and p.z>-7.55 and p.z<-1.7 and p.y<2.78:
		return room("morozov/entrance",0,0,Vector3(-1.397,0,-4.22),PI*.5,p.z>-6.45 and p.z<-1.95)
	if absf(p.x)<3.2 and p.z>1.45 and p.z<8.35 and p.y<13.25:
		return room("morozov/stairs",0,0,Vector3(-2.28,.13,2.5),PI*.5,absf(p.x)<2.35 and p.z<7.9)
	if absf(p.x)>20. or absf(p.x)<10. or p.y>3.1: return {}
	var i := (0 if p.x<0 else 2)+(0 if p.z<.5 else 1)
	# Prefer the actual occupied suite over any other open door across the yard.
	for index in [i,i^1]:
		var key: String = MOROZOV[index]
		var parent = demo.interiors.suites[key].get_parent_node_3d()
		var q: Vector3 = parent.to_local(p)
		var inside := absf(q.x)<3.88 and absf(q.z)<3.5
		if not inside:
			if q.z<3.5 or q.z>7. or absf(q.x)>3.5: continue
			if demo.interiors.door_colliders["morozov/north/demo/"+key+"/door"].position.x<1.: continue
		return room("morozov/"+key,0,index,parent.to_global(Vector3(3.32,.03,1.1)),-PI*.5,inside)
	return {}
