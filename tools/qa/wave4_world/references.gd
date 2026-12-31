extends SceneTree
func _initialize():
	var data=JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[-1]))
	var unique:={}
	for item in data:
		var path:String=item[2]
		assert(ResourceLoader.exists(path),path)
		var res=ResourceLoader.load(path)
		assert(res!=null,path)
		if path.ends_with(".jpg"):
			assert(ResourceLoader.get_resource_uid(path)!=-1 and res.get_width()>0)
		unique[path]=true
	print("RESOLVED ",data.size()," rows, ",unique.size()," unique")
	quit()
