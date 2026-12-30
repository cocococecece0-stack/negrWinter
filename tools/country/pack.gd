extends SceneTree
func _initialize():
	var data:=Resource.new()
	data.set_meta("heights",FileAccess.get_file_as_bytes("res://tools/country/height.tmp"))
	data.set_meta("habitat",FileAccess.get_file_as_bytes("res://tools/country/ecology.tmp"))
	data.set_meta("depth",FileAccess.get_file_as_bytes("res://tools/country/seabed.tmp"))
	assert(data.get_meta("depth").size()==2401*2401)
	assert(data.get_meta("habitat").size()==1201*1201*4)
	data.set_meta("network",JSON.parse_string(FileAccess.get_file_as_string("res://tools/country/network.tmp")))
	assert(data.get_meta("heights").size()==2401*2401*2)
	assert(ResourceSaver.save(data,"res://native/country/basin.res",ResourceSaver.FLAG_COMPRESS)==OK)
	quit()
