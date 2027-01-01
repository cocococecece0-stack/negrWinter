extends SceneTree

const Bed=preload("strata.gd")
const FILE="res://native/noctis_rift/bed.res"

func _initialize():
	var source:=Bed.new()
	source.build()
	var rock:=source.mesh()
	assert(rock.get_aabb().position.y< -58. and rock.get_aabb().end.y<.01)
	if OS.get_cmdline_user_args().has("--verify"):
		var current:=load(FILE) as ArrayMesh
		assert(current.get_meta("terrain")==rock.get_meta("terrain"))
		assert(current._surfaces==rock._surfaces)
	else:
		assert(ResourceSaver.save(rock,FILE,ResourceSaver.FLAG_COMPRESS)==OK)
	print("N7_BED ",rock.get_aabb()," indices ",rock.surface_get_array_index_len(0)," bytes ",FileAccess.get_file_as_bytes(FILE).size())
	quit()
