extends SceneTree
## Run on an imported checkout. No viewport capture or game save.
const BASE := "res://assets/pbr_refinement/"
var checked := {}

func _initialize():
	call_deferred("_verify")

func _check(mat: ShaderMaterial, slot: String, path: String):
	var tex: Texture2D = mat.get_shader_parameter(slot)
	assert(tex==load(path),str(slot," ",path))
	if not path.begins_with(BASE): return
	var params := ConfigFile.new()
	assert(params.load(path+".import")==OK)
	assert(tex.get_width()==1024 and tex.get_height()==1024 and tex.get_image().has_mipmaps())
	for format in ["astc","bptc"]:
		assert(FileAccess.file_exists(params.get_value("remap","path."+format,"")),path)
	assert(params.get_value("params","compress/normal_map")== (1 if "nor_gl" in path else 2))
	assert(not params.get_value("params","process/normal_map_invert_y"))
	checked[path] = true

func _verify():
	root.disable_3d = true
	var demo = load("res://native/morozov_destructible_demo.tscn").instantiate()
	demo.sandbox_run = true
	root.add_child(demo)
	demo.world.transient = true
	demo.mission._set_stage(3)
	demo.mission._process(.016)
	demo.districts.signals = 255
	demo.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7},true)
	for city in [0,8,9,10]:
		assert(demo.districts.travel(city))
		await process_frame
		await process_frame
		var kit = get_first_node_in_group("architecture_orders")
		assert(kit and kit.material.get_shader_parameter("district")==maxi(0,city-7))
		for i in 3:
			var ch: String = ["diff","nor_gl","arm"][i]
			var finish: String = ["finish_base","finish_normal","finish_orm"][i]
			assert(kit.material.get_shader_parameter(finish) is Texture2D)
			match city:
				0:
					_check(kit.material,finish,"res://assets/streets/snow_01_"+ch+"_1k.jpg")
				8:
					var street = demo.districts.chapter.art.street
					for slot in ["aggregate","slab"]:
						var prefix: String = "aggregate" if slot=="aggregate" else "flags"
						var src: String = "asphalt_05" if slot=="aggregate" else "concrete_pavement_02"
						var file: String = "res://assets/aurelia_art/"+src if i==2 else BASE+prefix
						_check(street,slot+"_"+ch,file+"_"+ch+"_1k.jpg")
				9:
					_check(kit.material,finish,BASE+"river_"+ch+".jpg")
					assert(kit.freight.get_shader_parameter("industrial"))
					var suffix: String = ["","_n","_arm"][i]
					_check(demo.districts.line.view.paving,"cement"+suffix,BASE+"quay_"+("armh.png" if i==2 else ch+"_1k.jpg"))
				10:
					var src := "res://assets/noctis/castle_wall_slates" if i==2 else BASE+"ashlar"
					_check(preload("res://assets/noctis/finish.gd").material(),"wall_"+ch,src+"_"+ch+"_1k.jpg")
	assert(checked.size()==12)
	print("PBR_PASS 4 live cities, 12 plates, original film inputs, mipmaps, ASTC/BPTC and normal flags")
	demo.free()
	quit()
