extends SceneTree
const G = preload("res://native/interface/geography.gd")
func _initialize():
	var ids := {}
	var courts := {}
	for city in 4:
		var n := 0
		for k in G.cover(G.LIMIT[city],city):
			var raw := G.tile(k)
			assert(G.tile(k)==raw)
			var source := G.P.survey(k)
			for i in range(0,raw.size(),G.STRIDE):
				var part := int(raw[i+G.Col.CORNER])
				var id := G.stable(k,part)
				assert(not ids.has(id))
				ids[id]=true
				var lot := G.P.pier(k.x-160,1 if part>=4 else -1,part%4) if city==3 else source[part]
				var rect := G.footprint(raw,i)
				assert(rect.get_center().is_equal_approx(G.xz(lot.position())))
				assert(rect.size.is_equal_approx(G.xz(lot.extent)))
				assert(lot.floors==int(raw[i+5]) and lot.style==int(raw[i+6]) and is_equal_approx(lot.extent.y,raw[i+4]))
				if lot.built(): n+=1
				if lot.kind==G.P.Use.GALLERY: courts[id]=true
		print("INDEX ",city," ",n," POI ",G.poi(city).size())
		assert(n==[22381,1405,140,24][city])
	assert(courts.size()==137)
	print("GEOGRAPHY_PASS ids=",ids.size()," galleries=",courts.size())
	quit()
