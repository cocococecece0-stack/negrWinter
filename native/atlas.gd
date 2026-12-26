extends Control

var game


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
	var hero = at(game.hero.position)
	if game.goal() != null:
		draw_dashed_line(hero, at(game.goal()), Color("ffb24e"), 1.6, 4.)
		draw_arc(at(game.goal()), 14, 0, TAU, 40, Color("ffb24e"), 2, true)
	draw_circle(hero, 4, Color("7affc8"))
	draw_line(hero, hero + Vector2.UP.rotated(-game.yaw) * 12, Color("7affc8"), 2.)
