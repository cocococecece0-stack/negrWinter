extends "res://tools/horizon/measure.gd"
## Run as the same external script from both worktrees. All coordinates
## relative to city.point() / Noctis HUB per the production measurement path.
func itinerary():
	return [
		["north-court",0,Vector3(110,1.69,-91.4),Vector3(121,5,-81),2],
		["foundry",2,Vector3(10,1.69,108.6),Vector3(21,5.8,119),1],
		["exchange",8,Vector3(100,2.1,5),Vector3(100,18,95),0],
		["station-wet",8,Vector3(-12,1.68,6),Vector3(-24,6,24),2],
		["canal-market",9,Vector3(49,2.1,56),Vector3(49,3,-26),0],
		["quay-rain",9,Vector3(-144,1.67,308),Vector3(-124,4,316),3],
		["lantern",10,Vector3(-3.8,1.66,68),Vector3(0,6,79.55),0],
		["belfry",10,Vector3(111,24,34),Vector3(83,16,9),1],
	]

func _view(view):
	await super._view(view)
	var out := OS.get_environment("STREET_QA_DIR")
	if out.is_empty() or not render: return
	# Developer inspection of the submitted frame after timing stops.
	var shot := root.get_texture().get_image()
	assert(shot.save_png(out.path_join(view[0]+".png"))==OK)
