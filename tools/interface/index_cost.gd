extends SceneTree
const G=preload("res://native/interface/geography.gd")
func _initialize():
	var started:=Time.get_ticks_usec()
	G.prepare()
	var cold:=Time.get_ticks_usec()-started
	var cells:=G.cover(G.LIMIT[0],0)
	var expected:=G.skylines.duplicate()
	assert(G.tiles.size()==7040 and expected.size()==7040)
	var instant:=Time.get_ticks_usec()
	for k in cells: G.summary(k)
	var hit:=Time.get_ticks_usec()-instant
	G.skylines.clear()
	G.tiles.clear()
	G.from_generators=true
	instant=Time.get_ticks_usec()
	for k in cells: assert(G.summary(k).is_equal_approx(expected[k]))
	print("INDEX_PASS Morozov load / lookup / live survey (us) ",[cold,hit,Time.get_ticks_usec()-instant])
	quit()
