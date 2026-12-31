extends RefCounted
## Keep the old family and market assertions, approach the real upstairs door.
const A=preload("res://native/interior_world/homes/addresses.gd")

static func enter(route,zone:String,position_in_lobby:=true)->bool:
	var id:String=A.DOORS[zone]
	if position_in_lobby:
		await route.spawn(A.LANDINGS[id]-Vector3.UP*.93)
		await route.ticks(35)
	route.check(route.stream.zone==zone and not route.manager.context().home,"public approach "+zone)
	if not route.stream.active: return false
	var door:=A.entrance(id)
	var fixture=route.stream.active
	await route.go(fixture.to_global(door+Vector3.BACK*1.94))
	route.aim_at(fixture.to_global(door+Vector3(0,1.38,.12)))
	route.tap("USE")
	await route.ticks(34)
	route.check(route.stream.zone=="home/"+id,"private entry "+zone)
	return route.stream.zone=="home/"+id
