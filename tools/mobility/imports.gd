extends SceneTree
## Editor checkout. Count actual imported payload once per file, excluding
## both raw donors and the other GPU format. Does not imply residency.
const Catalog = preload("res://native/transport/garage/catalog.gd")
const Street = preload("res://native/transport/garage/street.gd")
var sizes := {"mobile":0,"pc":0,"far":0,"boarding":0,"astc":0,"bptc":0}
var glbs := 0
var maps := 0

func _bytes(path: String) -> int:
	var file := FileAccess.open(path,FileAccess.READ)
	assert(file and file.get_length()>0,path)
	return file.get_length()

func _map(path: String):
	var cfg := ConfigFile.new()
	assert(cfg.load(path+".import")==OK)
	assert(cfg.get_value("params","mipmaps/generate"))
	for key in ["astc","bptc"]:
		sizes[key]+=_bytes(cfg.get_value("remap","path."+key))
	if "liner_gl" in path or "nor_gl" in path:
		assert(cfg.get_value("params","compress/normal_map")==1)
		assert(cfg.get_value("params","process/normal_map_invert_y")==("liner_gl" in path))
	maps+=1

func _audit(path: String, tier: String):
	var cfg := ConfigFile.new()
	assert(cfg.load(path+".import")==OK and cfg.get_value("deps","source_file")==path)
	var size := _bytes(cfg.get_value("remap","path"))
	sizes[tier]+=size
	var donor: Node = load(path).instantiate()
	var parts := donor.find_children("*","MeshInstance3D",true,false)
	if donor is MeshInstance3D: parts.append(donor)
	assert(not parts.is_empty())
	var counts := 0
	for part: MeshInstance3D in parts:
		var mesh := part.mesh
		assert(mesh and mesh.get_aabb().size.is_finite())
		for i in mesh.get_surface_count():
			var format: int = mesh.surface_get_format(i)
			for bit in [Mesh.ARRAY_FORMAT_NORMAL,Mesh.ARRAY_FORMAT_TANGENT,Mesh.ARRAY_FORMAT_TEX_UV]:
				assert(format & bit,path+" "+str(part.name))
			counts+=mesh.surface_get_array_index_len(i)/3
	assert(counts>0)
	print("IMPORT ",path," meshes ",parts.size()," triangles ",counts," bytes ",size)
	donor.free()
	glbs+=1

func _initialize():
	call_deferred("_run")

func _run():
	for model in Catalog.Fleet:
		for level in ["mobile","pc","far"]: _audit(model.root+level+".glb",level)
		if model.has("atlas") or model.has("trim_atlas"): continue # shared plates audited below
		for plate in ["liner","liner_gl","liner_orm"]: _map(model.root+plate+".png")
	for id in Street.Axles:
		for level in ["mobile","pc","far"]: _audit(Street.Root+id+"/"+level+".glb",level)
	_audit(Street.Root+"coach/boarding.glb","boarding")
	for plate in ["liner","liner_gl","liner_orm"]: _map(Street.Root+plate+".png")
	for plate in ["diff","nor_gl","arm"]: _map("res://assets/interior_world/"+plate+".jpg")
	print("ROAD before optional fittings ",sizes)
	if ResourceLoader.exists("res://assets/transport/road/fittings/mobile.glb"):
		for level in ["mobile","pc","far"]:
			_audit("res://assets/transport/road/fittings/"+level+".glb",level)
	for level in ["mobile","pc"]: _audit("res://assets/transport/road/v3/voyage/"+level+".glb",level)
	print("PASS ",glbs," GLB and ",maps," maps ",sizes)
	quit()
