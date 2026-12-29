extends SceneTree
## Bake from parcel.gd; no live map, world slot, GPU or capture required.
const G=preload("res://native/interface/geography.gd")
func _initialize():
	G.from_generators=true
	var now:=Time.get_ticks_msec()
	for city in 4:
		for k in G.cover(G.LIMIT[city],city): G.summary(k)
	var result:=Resource.new()
	result.set_meta("atlas_version",G.VERSION)
	result.set_meta("stride",G.STRIDE)
	result.set_meta("lots",G.tiles)
	result.set_meta("blocks",G.skylines)
	var err:=ResourceSaver.save(result,G.INDEX,ResourceSaver.FLAG_COMPRESS)
	print("ATLAS_BUILD ",G.tiles.size()," sectors ",Time.get_ticks_msec()-now," ms ",error_string(err))
	quit(err)
