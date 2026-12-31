extends SceneTree
# Force compilation of source-derived programs even when the owning district
# is unloaded. Check that changing a live finish never modifies the donor.
func _initialize():
	var lib=preload("res://native/rendering/v4/library.gd").new()
	var count:=0
	for name in lib.DOMAINS:
		var prefix:="res://" if name.begins_with("assets/") else "res://native/"
		var file:String=prefix+name+".gdshader"
		assert(ResourceLoader.exists(file),file)
		var shader:Shader=load(file)
		var before:=shader.code
		var domain:String=lib.DOMAINS[name]
		print("PROGRAM ",name," ",domain)
		var local:Shader=lib.derive(shader,domain)
		assert(shader.code==before)
		assert(local and local!=shader and lib.derive(shader,domain)==local)
		var names:=[]
		for row in local.get_shader_uniform_list():names.append(row.name)
		for prop in shader.get_shader_uniform_list():assert(prop.name in names)
		assert("WorldWetness" in names)
		count+=1
	assert(count==lib.DOMAINS.size() and count>=35)
	lib.release()
	print("VARIANTS_PASS ",count)
	quit()
