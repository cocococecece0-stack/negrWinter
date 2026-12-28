extends RefCounted
## Static crew shuttles. One berth per five-by-five set of tiles, clear
## of the carriageway, footpath, station, lots, M10 and airfield apron.
const Kit = preload("res://native/morozov_props/kit.gd")

static func berth(city, tile: StaticBody3D, district: int):
	var cell := Vector2i(roundi(tile.position.x*.01),roundi(tile.position.z*.01))
	var delta: Vector2i = cell-city.CENTERS[district]
	# A service car every third block, with a compact shadow proxy.
	# Keep away from the quay stacks, main doors, M10 and walk axes.
	if delta.x%3==0 and delta.y%3==0 and not tile.has_node("UtilityEstate"):
		var line := -1. if district in [0,2,4,7] else 1.
		var x := (34.36+posmod(cell.x+3*cell.y+district,3)*1.27)*line
		var bay := Transform3D(Basis(Vector3.UP,line*PI*.5),Vector3(x,-.094,-13.68))
		var wagon := Kit.fixture(tile,"UtilityEstate","estate",district,bay,24. if Kit.Visual.mobile() else 38.,104.,Kit.Library.ESTATE)
		_hull(city,tile,wagon,Vector3(1.762,1.407,4.341),.797)
	if delta.x%5 or delta.y%5 or tile.has_node("CrewCoach"): return
	var side := -1. if district in [0,3,4,7] else 1.
	var slot := posmod(cell.x*3+cell.y+district,4)
	var point := Vector3(13.86*side,-.096,-35.1+slot*1.66)
	var pose := Transform3D(Basis(Vector3.UP,PI if side>0 else 0.),point)
	var length_m := 27. if Kit.Visual.mobile() else 43.
	var shell := Kit.fixture(tile,"CrewCoach","coach",district,pose,length_m,125.,Kit.Library.COACH)
	var glass := MeshInstance3D.new()
	glass.name = "Saloon"
	glass.mesh = Kit.mesh("windscreen")
	glass.custom_aabb = shell.custom_aabb
	glass.visibility_range_end = length_m
	var safety := StandardMaterial3D.new()
	safety.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	safety.albedo_color = Color(.21,.32,.37,.56)
	safety.roughness = .147
	safety.metallic_specular = .71
	glass.material_override = safety
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.add_child(glass)
	_hull(city,tile,shell,Vector3(2.381,2.684,7.091),1.531)

static func _hull(city, tile: StaticBody3D, shell: MeshInstance3D, hull: Vector3, height: float):
	var offset := Vector3.UP*height
	# Hull is axis-aligned in tile space, while the shadow follows the body.
	city._solid(tile,shell.position+offset,(shell.basis*hull).abs())
	var shade := MeshInstance3D.new()
	var proxy := BoxMesh.new()
	proxy.size = hull*Vector3(.974,.96,.98)
	shade.mesh = proxy
	shade.position = offset
	shade.visibility_range_end = 86.
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shell.add_child(shade)
