extends "res://tools/living_v4/towns.gd"
## Reuse the original four-town family, offer, cat, age and call assertions.
## Only the street approach has moved. Public rooms must no longer grant a home.
const A=preload("res://native/interior_world/homes/addresses.gd")
func arrive_room(zone:String,point:Vector3):
	if zone=="morozov/flat01":
		await super.arrive_room(zone,point)
		return
	if zone=="xinhai/tea":
		await spawn(point)
		await ticks(35)
		check(stream.zone==zone and not manager.context().home,"tea court is public")
		zone="xinhai/1"
	var id:String=A.DOORS[zone]
	await spawn(A.LANDINGS[id]-Vector3.UP*.93)
	await ticks(35)
	check(stream.zone==zone and not manager.context().home,"correct landing "+zone)
	var door:=A.entrance(id)
	var fixture=stream.active
	await go(fixture.to_global(door+Vector3.BACK*1.94))
	aim_at(fixture.to_global(door+Vector3(0,1.38,.12)))
	tap("USE")
	await ticks(34)
	check(stream.zone=="home/"+id,"private entry "+zone)
	if stream.zone!="home/"+id: return
	await super.arrive_room(stream.zone,stream.active.to_global(Vector3(2.58,0,6.04)))
	if id=="canal" and not family.is_empty():
		check(manager.kitchen.art.visible,"family photo follows move")
