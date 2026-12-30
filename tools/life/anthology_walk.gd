extends "res://tools/life/anthology.gd"
## Traverse from district arrivals, with no movement by script inside a walk.
var total := 0.
var destinations := []

func _run():
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not args.has("--life-test"):
		quit(2)
		return
	await launch()
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(6)
	director = p.life.encounters
	await journey(1,"01",[[0,25],[0,9],[13,7],[21.64,7],[21.64,13.3]])
	await journey(6,"04",[[0,25],[0,9],[13,7],[19,7],[19,12.7]])
	await journey(4,"06",[[0,25],[0,9],[12,6],[24,6],[24,18.76]])
	await journey(8,"10",[[14,3],[22,4],[22,10.79]],3)
	await journey(8,"13",[[0,25],[0,8],[13,5],[24,5],[24,17.12]],0)
	await journey(8,"14",[[-12,5],[-23,6],[-23,10.63]],3)
	await journey(9,"20",[[116,-13],[100,-12],[100,3],[100,11.75],[107,11.75]],2)
	await journey(9,"22",[[0,-290],[8,-290]])
	await journey(9,"24",[[214,15],[202,14],[198.25,16.27]],3)
	await journey(10,"26",[[9,33],[9,49],[9,63],[4,68],[-10,72],[-14.29,78.53]],0)
	await journey(10,"28",[[107,24],[116,21.5],[129,21.5],[146,21.5]],1)
	await journey(10,"30",[[209,33],[209,49],[209,63],[204,68],[200,68.5]],2)
	check(destinations.size()==12 or args.has("--only"),"addresses")
	print("WALK ",destinations," metres=",total," checks=",checks," issues=",issues.size())
	quit(int(not issues.is_empty()))

func journey(zone: int, key: String, points: Array, visit := -1):
	if args.has("--only") and not args.has(key): return
	print("ROUTE ",key)
	if zone!=city.district: check(city.travel(zone),"enter")
	if zone==8: city.chapter.visit(visit)
	if zone==9:
		if visit>=0: city.canal.visit(city,visit)
		else:
			demo.transit.toggle()
			await ticks(4)
			var button = demo.transit.local_stops[5]
			check(button.visible,"express on map")
			demo.transit.handle(button.get_global_rect().get_center())
			await ticks(11)
			await go(Vector3(12004.6,0,32))
			tap("USE")
			await ticks(12)
			check(city.line.aboard and city.line.destination==0,"gardens express")
			await ticks(625)
			check(p.is_on_floor() and city.line.station==0 and not city.line.moving(),"gardens arrival")
	if zone==10: city.night_city.visit(visit)
	await ticks(21)
	var start: Vector3 = p.position
	var hub: Vector3 = city.point(zone) if zone<10 else Vector3(16000,0,0)
	if zone==8: hub += city.chapter.PLAZAS[visit]
	var length := 0.
	for pair in points:
		var here: Vector3 = p.position
		await go(hub+Vector3(pair[0],0,pair[1]))
		check(p.is_on_floor() and absf(p.position.y-.81)<.32,"level "+key)
		length+=here.distance_to(p.position)
	if key=="28":
		await lift_trip(true)
		for pt in [[146,26.37],[154,26.37],[154,24.82],[156,24.82]]:
			var here: Vector3 = p.position
			await go(hub+Vector3(pt[0],32,pt[1]))
			length+=here.distance_to(p.position)
	await ticks(11)
	check(director.active and director.active.id==key,"at address "+key)
	destinations.append(key)
	total+=length
	print("WALKED ",key," ",start," ",p.position," ",length)
