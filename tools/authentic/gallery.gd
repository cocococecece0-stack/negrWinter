extends "res://tools/interior_world/gallery_sweep.gd"
var versions := {}
func inspect(expected: String):
	await super.inspect(expected)
	var f=stream.active
	var key: String=str(f.desk.name)+"/"+str(f.stock.version)
	versions[key]=versions.get(key,0)+1
	await preload("audit.gd").cases(self,expected)
	print("VERSIONS ",visited.size()," ",versions)
