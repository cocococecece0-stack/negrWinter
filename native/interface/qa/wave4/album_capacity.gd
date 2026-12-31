extends SceneTree
const Album=preload("../../phone/album.gd")
func _initialize():
	assert(OS.get_cmdline_user_args().has("--disposable"))
	var gallery=Album.new("qa-album-"+str(Time.get_ticks_usec()))
	var shot:=Image.create_empty(32,18,false,Image.FORMAT_RGB8)
	shot.fill(Color("d8b46c"))
	var scope:={"region_id":"NOCTIS","timeline_id":"test"}
	for i in Album.CAP:
		assert(gallery.add(shot,scope,{"zoom":1.5},true))
	assert(gallery.files.size()==40)
	var protected_file:String=gallery.files[-1]
	var oldest_ordinary:String=gallery.files[-2]
	pin(gallery.folder+protected_file+".cfg")
	assert(gallery.add(shot,scope,{},true))
	assert(gallery.files.size()==40 and gallery.files.has(protected_file) and not gallery.files.has(oldest_ordinary))
	assert(not gallery.remove(protected_file))
	for name in gallery.files: pin(gallery.folder+name+".cfg")
	assert(not gallery.add(shot,scope,{},true))
	gallery.reload()
	assert(gallery.files.size()==40 and gallery.metadata(protected_file).get("zoom")==1.5)
	for name in DirAccess.get_files_at(gallery.folder): assert(not name.ends_with(".part"))
	print("ALBUM_CAP_PASS 40 including protected; oldest eligible, full protected album, reload, no unfinished files")
	quit()
func pin(path:String):
	var cfg:=ConfigFile.new()
	assert(cfg.load(path)==OK)
	var meta:Dictionary=cfg.get_value("view","tags")
	meta.pinned=true
	cfg.set_value("view","tags",meta)
	assert(cfg.save(path)==OK)
