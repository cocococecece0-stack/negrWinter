extends SceneTree
## Verify both desktop and mobile files on disk, even on a desktop-only runner.
func _initialize():
	var bytes := {"astc":0,"bptc":0}
	for channel in ["gl","orm"]:
		var config := ConfigFile.new()
		assert(config.load("res://assets/morozov_v4/louvres_"+channel+".png.import")==OK)
		assert(config.get_value("params","compress/mode")==2)
		assert(config.get_value("params","compress/high_quality"))
		assert(config.get_value("params","compress/normal_map")== (1 if channel=="gl" else 2))
		assert(not config.get_value("params","process/normal_map_invert_y"))
		assert(config.get_value("params","mipmaps/generate"))
		for platform in bytes:
			var file := FileAccess.open(config.get_value("remap","path."+platform),FileAccess.READ)
			assert(file and file.get_buffer(4).get_string_from_ascii()=="GST2")
			assert(file.get_32()==1 and file.get_32()==512 and file.get_32()==512)
			file.seek(36)
			assert(file.get_32()==0 and file.get_16()==512 and file.get_16()==512)
			assert(file.get_32()==9)
			assert(file.get_32()==(Image.FORMAT_ASTC_4x4 if platform=="astc" else Image.FORMAT_BPTC_RGBA))
			var size := 0
			for level in 10:
				var blocks := maxi(1,128>>level)
				size += blocks*blocks*16
			assert(file.get_length()==file.get_position()+size)
			bytes[platform] += size
	print("PANEL_MAPS_PASS ",bytes)
	quit()
