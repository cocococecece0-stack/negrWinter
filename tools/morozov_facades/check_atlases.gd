extends SceneTree
## Run from the editor checkout after --import. Inspect both real Godot 4.7.2
## GPU payloads, even on a machine that cannot select ASTC as an active format.
const ROOT := "res://assets/morozov/facades/"
var counts := {"astc": 0, "bptc": 0}
var worst_wrap := 0.0

func _initialize():
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"SOURCES.json")).layout
	for pack in ["masonry", "cladding", "joinery"]:
		assert(layout[pack].size()==4)
		for channel in ["diffuse","nor_gl","arm"]:
			var path: String = ROOT+pack+"_"+channel+".svg"
			var side := 1024 if channel=="arm" else 2048
			_payloads(path, side, channel=="nor_gl")
			_tiles(path, side, channel=="nor_gl")
	_payloads(ROOT+"reflection.svg", 1024, false)
	_payloads(ROOT+"bay_ao.svg", 1024, false)
	assert(counts.astc>0 and counts.astc==counts.bptc)
	print("FACADE_ATLAS_PASS payload_bytes=",counts," max_mean_wrap_error=",worst_wrap)
	quit()

func _payloads(path: String, size: int, normal: bool):
	var config := ConfigFile.new()
	assert(config.load(path+".import")==OK)
	assert(config.get_value("params","compress/mode")==2)
	assert(config.get_value("params","compress/high_quality"))
	assert(config.get_value("params","mipmaps/generate"))
	assert(config.get_value("params","compress/normal_map")== (1 if normal else 2))
	for suffix in counts:
		var file := FileAccess.open(config.get_value("remap","path."+suffix),FileAccess.READ)
		assert(file!=null, path+" "+suffix)
		assert(file.get_buffer(4).get_string_from_ascii()=="GST2")
		assert(file.get_32()==1 and file.get_32()==size and file.get_32()==size)
		file.seek(36)
		assert(file.get_32()==0) # GPU block data
		assert(file.get_16()==size and file.get_16()==size)
		var mips := file.get_32()
		assert((1<<mips)==size)
		var format := file.get_32()
		assert(format==(Image.FORMAT_ASTC_4x4 if suffix=="astc" else Image.FORMAT_BPTC_RGBA))
		var bytes := 0
		for level in mips+1:
			var blocks := maxi(1,(size>>level)>>2)
			bytes += blocks*blocks*16
		assert(file.get_length()==file.get_position()+bytes, path)
		counts[suffix] += bytes

func _tiles(path: String, size: int, normal: bool):
	# Detect unsupported SVG layers, missing/duplicated plates and a mismatched
	# wrap margin. Measure JPEG reconstruction error across the duplicate bands.
	var sheet := Image.new()
	assert(sheet.load_svg_from_string(FileAccess.get_file_as_string(path))==OK)
	assert(sheet.get_size()==Vector2i(size,size))
	var side := size>>1
	var border := side>>5
	var period := side-2*border
	var fingerprints := {}
	for tile in 4:
		var start := Vector2i(tile%2,tile>>1)*side
		var pixels := PackedColorArray()
		var error := 0.0
		var probes := 0
		for i in range(0,side,7):
			for j in [1,border-1,border,2*border-2]:
				for dir in [Vector2i.RIGHT, Vector2i.DOWN]:
					var p: Vector2i = start+Vector2i(i,j) if dir==Vector2i.DOWN else start+Vector2i(j,i)
					var a := sheet.get_pixelv(p)
					var b := sheet.get_pixelv(p+dir*period)
					assert(a.a>.99 and b.a>.99, path)
					if normal: assert(a.b>.38)
					error += maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))
					pixels.append(a)
					probes += 1
		worst_wrap = maxf(error/probes,worst_wrap)
		assert(error/probes<.025,path)
		fingerprints[hash(pixels)] = true
	assert(fingerprints.size()==4, path)
