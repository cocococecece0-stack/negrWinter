extends Control

var game
var guide := preload("mobile/radar.gd").new()


func at(p):
	return Vector2(168, 168) + Vector2(p.x, p.z) * .151


func _draw():
	var ink = Color("2b4757")
	draw_rect(Rect2(0, 0, 336, 336), Color("101e2d"))
	for j in range(1, 12):
		draw_line(Vector2(j * 28, 0), Vector2(j * 28, 336), ink, .7)
		draw_line(Vector2(0, j * 28), Vector2(336, j * 28), ink, .7)
	for entry in game.city.solids:
		var b: AABB = entry[0]
		if not entry[1].visible:
			continue
		var pos = at(b.position)
		var sz = Vector2(b.size.x, b.size.z) * .151
		if b.size.x == 22:
			draw_circle(pos + sz * .5, 2.7, Color("3a605f"))
		else:
			draw_rect(Rect2(pos, sz), Color("506276"))
	for n in 5:
		var pt = at(game.points[n])
		draw_circle(pt, 11, Color("12202d"))
		draw_arc(pt, 11, 0, TAU, 32, Color("ebba67"), 1.3, true)
		draw_string(
			ThemeDB.fallback_font,
			pt + Vector2(-4, 5),
			str(n + 1),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			Color("ffe5ba")
		)
	for i in 6:
		var pos = at(game.city.gates[i])
		draw_arc(
			pos, 4, 0, TAU, 24, Color("7af3ef") if i in game.seals else Color("92a8ce"), 2, true
		)
	if is_instance_valid(game.retreat):
		var bath = at(game.retreat.BATH_CENTER)
		draw_rect(Rect2(bath-Vector2(4,4),Vector2(8,8)),Color("e5a46d"))
	var hero = at(game.hero.position)
	if game.goal() != null:
		guide.avenue(game)
		if guide.route.size()>1:
			var path := PackedVector2Array()
			for step in guide.route: path.append(Vector2(168,168)+step*.151)
			draw_polyline(path,Color("ffb24e"),1.75,true)
		draw_arc(at(game.goal()), 14, 0, TAU, 40, Color("ffb24e"), 2, true)
	draw_circle(hero, 4, Color("7affc8"))
	# The aircraft arrow sits above the route, with a matte halo to stay
	# visible on pale icons. Range bar uses the same 0.151 px/m as the map.
	var direction := Vector2.UP.rotated(-float(game.hero.rotation.y))
	var side := direction.orthogonal()
	var glyph := PackedVector2Array([hero + 8*direction, hero - 5*direction + 4*side,
		hero - 3*direction, hero - 5*direction - 4*side])
	draw_colored_polygon(glyph,Color("a1f7dc"))
	var north := Vector2(313,18)
	draw_string(ThemeDB.fallback_font,north + Vector2(-4,0),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("e3dec9"))
	draw_line(north + Vector2(0,5),north + Vector2(0,16),Color("d5ad7e"),1.5,true)
	var scale_at := Vector2(12,318)
	draw_line(scale_at,scale_at + Vector2(37.75,0),Color("b5cbcc"),1.35,true)
	for dx in [0,37.75]:
		draw_line(scale_at + Vector2(dx,2),scale_at + Vector2(dx,-3),Color("b5cbcc"),1.35,true)
	draw_string(ThemeDB.fallback_font,scale_at + Vector2(0,-7),"250 м",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("c8d4d6"))
	draw_string(ThemeDB.fallback_font,Vector2(3,364),"◇  Цель     ○  Врата     ▲  Курьер",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("bdd1d3"))
