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
	var skies:={
		"v4/membrane":"fabric_arm",
		"v4/condensation":"drift","v4/puffs":"rain_wind",
		"v4/precipitation":"phase","v4/ribbon":"ion",
		"wave4/clouds/towers":"placement","wave4/clouds/bank":"deck",
		"wave4/vfx/pillar":"intensity","wave4/sky/horizon":"moon_dir"}
	for path in skies:
		var atmosphere:Shader=load("res://native/rendering/"+path+".gdshader")
		var found:=false
		for param in atmosphere.get_shader_uniform_list():
			if param.name==skies[path]:found=true
		assert(found,path)
	print("WEATHER_PROGRAMS ",skies.size())
	lib.release()
	print("VARIANTS_PASS ",count)
	quit()
