extends SceneTree
func _initialize():
	var data:=Resource.new()
	data.set_meta("heights",FileAccess.get_file_as_bytes("res://tools/country/height.tmp"))
	data.set_meta("network",JSON.parse_string(FileAccess.get_file_as_string("res://tools/country/network.tmp")))
	assert(data.get_meta("heights").size()==2401*2401*2)
	assert(ResourceSaver.save(data,"res://native/country/basin.res",ResourceSaver.FLAG_COMPRESS)==OK)
	quit()
