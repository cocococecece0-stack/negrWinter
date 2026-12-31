extends SceneTree
const Atlas=preload("../../atlas.gd")
func _initialize(): call_deferred("run")
func run():
	var a=Atlas.new()
	var b=Atlas.new()
	for initial in [false,true]:
		root.disable_3d=initial
		a.cover(root)
		a.cover(root)
		b.cover(root)
		assert(root.disable_3d)
		a.uncover()
		assert(root.disable_3d)
		b.uncover()
		b.uncover()
		assert(root.disable_3d==initial and not root.has_meta(Atlas.COVER_KEY))
	print("ATLAS_COVER_PASS nested owners, repeated disposal, original 3D state preserved")
	quit()
