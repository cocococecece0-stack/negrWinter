extends "res://tools/horizon/measure.gd"
## Same scene, weather, clip, camera and 16+12 frames as the base route.
## Optional readback of the already submitted last frame, outside all timers.
const VIEWS := ["north-courtyard-east","exchange-other-avenue","xinhai-east-bank","noctis-belfry-court"]

func _view(view):
	await super._view(view)
	var out := OS.get_environment("URBAN_FRAME_DIR")
	if out.is_empty() or not render or view[0] not in VIEWS: return
	var pixels := root.get_texture().get_image()
	assert(not pixels.is_empty())
	var path := out.path_join(str(view[0])+".png")
	var err := pixels.save_png(path)
	assert(err==OK)
	print("READBACK ",path," ",pixels.get_size())
