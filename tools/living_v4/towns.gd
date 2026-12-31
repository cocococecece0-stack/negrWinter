extends "res://tools/living_v4/scene.gd"
## Debug-only fast travel, time and positioning. The hands, near-contact
## checks, doors, ledger, climate, interior stream and saves are production.
const Household=preload("res://native/living_v4/home.gd")
var regions:=[]
var rooms:=[]
var family:=""
var calls:=[]
var outfits:=[]
func later(seconds:float):
	demo.causal.db.advance(seconds)
	await ticks(3)

func talk(w:String,offset:Vector3):
	await meet(w,offset)
	if not manager.life.event(w,"meet"): return
	check(perform(w,"invite"),"invite "+w)
	await later(24)
	var local:=perform(w,"visit")
	if not local: check(perform(w,"remote"),"switch to call "+w)
	check(perform(w,"reply"),"thank "+w)
	check(perform(w,"post"),"SMS "+w)
	var turn:Dictionary=manager.life.event(w,"post")
	check(demo.causal.restore_id(turn.event_id,true).ok and not manager.life.event(w,"post"),"undo text "+w)
	check(perform(w,"post"),"different turn "+w)
	await later(25.)
	check(perform(w,"read"),"read "+w)
	var plan:Dictionary=manager.life.pop.plan(w,demo.causal.db.tick)
	if manager.life.Pop.shift(manager.life.pop.records[w],demo.causal.db.tick)==1:
		var to:int=manager.life.pop.records[w].end
		await later(float(posmod(to-12-demo.causal.db.tick/1800,24))*30.+2.)
	check(perform(w,"call"),"call "+w)
	await ticks(290)
	check(not paused and calls.size()>=2 and calls[-1][0]==w and calls[-1][1]=="phone.reply","live phone "+w)
	check(perform(w,"plan"),"followup "+w)
	await later(10.)
	var site:String=manager.life.Book.PEOPLE[w][2]
	if p.life.citizens.live.has(site):
		p.position=p.life.citizens.live[site].global_position+Vector3.UP+offset
		await ticks(5)
	var outcome:="walk" if perform(w,"outing") else ("weather" if perform(w,"move") else "deferred")
	if outcome=="deferred": check(perform(w,"canceltrip"),"conflict "+w)
	regions.append(plan.region)
	print("NEIGHBOR ",w," local=",local," region=",plan.region," position=",p.position," next=",outcome," request=",turn.event_id)
	if w=="alina":
		await later(181.)
		check(perform(w,"pair"),"consent")

func arrive_room(zone:String,point:Vector3):
	if zone!="morozov/flat01":
		var approach=preload("res://tools/interior_world/households.gd")
		if zone=="xinhai/tea":
			await spawn(point)
			await ticks(35)
			check(stream.zone==zone and not manager.context().home,"tea court is public")
			zone="xinhai/1"
		if not await approach.enter(self,zone): return
		zone=stream.zone
		point=stream.active.to_global(Vector3(2.58,0,6.04))
	await spawn(point)
	await ticks(37)
	check(stream.zone==zone and stream.inside and manager.context().home,"mounted "+zone)
	if stream.zone!=zone or not is_instance_valid(manager.kitchen): return
	var variant:String=manager.context().zone
	if Household.address(manager.life)!=variant: check(perform("house","movein"),"move "+variant)
	check(perform(variant,"coffee") and perform(variant,"coat") and perform(variant,"decor"),"ritual "+variant)
	await ticks(32)
	var k=manager.kitchen
	check(k.liquid.visible and k.cup.material_override.albedo_color==Color("d8b46c"),"coffee and glaze "+variant)
	if family:
		var projection:Dictionary=manager.ui_snapshot(manager.context()).house
		check(family==projection.child_id and k.art.visible,"one family on move "+zone)
		if is_instance_valid(k.relative.art): outfits.append(zone)
	check(stream.find_children("KitchenMemories","Node3D",true,false).size()==1,"single interior "+zone)
	print("HOUSE ",zone," theme=",variant," child=",k.relative.stage," adult=",k.resident.role," coat=",k.coat.visible," cat=",is_instance_valid(k.kitten))
	rooms.append(variant)

func private_life():
	check(perform("alina","dinner"),"guest consent")
	await later(721.)
	check(perform("alina","home"),"same home")
	check(perform("alina","proposal"),"wedding proposal")
	await later(721.)
	check(perform("alina","wedding"),"shared decision")
	check(perform("alina","talk_future") and perform("alina","wait"),"optional pause")
	check(not perform("alina","birth"),"no instant birth")
	await later(721.)
	check(perform("alina","expect"),"future")
	await later(721.)
	check(perform("alina","birth"),"baby")
	family=manager.ui_snapshot(manager.context()).house.child_id
	check(not family.is_empty(),"identity")
	for age in 4:
		if age: check(perform("alina","age"),"age")
		check(perform("alina","family"),"personal chapter")
		await ticks(35)
		var k=manager.kitchen
		print("FAMILY id=",family," age=",age," model=",k.relative.stage," rings=",k.rings.visible," poses=",k.floor_spots.size())
		check(k.rings.visible and k.relative.stage==Household.AGES[age],"actual age lease "+str(age))
		check(manager.ui_snapshot(manager.context()).house.child_id==family,"identity across ages")
	check(perform("house","sleep"),"rest")
	check((12+demo.causal.db.tick/1800)%24==7,"morning")
	check(demo.world.save_world() and demo.world.load_world(),"disk reload")
	await ticks(36)
	check(manager.ui_snapshot(manager.context()).house.child_id==family,"family after reload")

func rescue():
	var book=p.life.encounters
	var origin:=Vector3(12008,-.09,-288)
	await spawn(origin+Vector3(-8,0,-2))
	await go(origin+Vector3(0,0,-2))
	await ticks(208)
	if not book.active or book.active.id!="22":
		check(false,"cat site")
		return
	var stage=book.active
	aim_at(stage.to_global(stage.targets.key[0]))
	await ticks(116)
	tap("USE")
	await ticks(10)
	await go(origin+Vector3(3.66,0,-1.05))
	await ticks(307)
	aim_at(stage.to_global(stage.targets.towel[0]))
	await ticks(12)
	tap("USE")
	await ticks(130)
	check(book.notes.result("22")=="dry","cat safe")
	print("CAT encounter=",book.notes.result("22")," phase=",stage.step)

func _run():
	if not OS.is_debug_build() or "--disposable" not in OS.get_cmdline_user_args() or not OS.get_environment("XDG_DATA_HOME"): quit(2);return
	await launch()
	manager=demo.causal.get_node("Neighborhood")
	manager.phone_cue.connect(func(w,_id,stage,_region): calls.append([w,stage]))
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(20)
	demo.world.transient=false
	await talk("alina",Vector3.FORWARD*1.55)
	var origin:Vector3=demo.interiors.suites.flat01.get_parent_node_3d().global_position
	await spawn(origin+Vector3(0,0,4.66))
	aim_at(origin+Vector3(0,1.35,3.5))
	keyboard(KEY_E)
	await ticks(20)
	check(demo.interiors.door_colliders["morozov/north/demo/flat01/door"].position.x>1.,"opening real door")
	await go(origin+Vector3(0,0,1.1))
	await go(origin+Vector3(1.8,0,1.1))
	check(stream.zone=="morozov/flat01" and stream.inside,"physical entrance")
	await arrive_room("morozov/flat01",origin+Vector3(1.8,0,1.1))
	await private_life()
	await arrive_room("morozov/workshop",demo.interiors.suites.workshop.get_parent_node_3d().global_position+Vector3(1.8,0,1.1))
	check(city.travel(8),"Aurelia")
	city.chapter.visit(0)
	await ticks(18)
	p.position=city.chapter.walkers[11].global_position+Vector3(0,1,1.8)
	await ticks(14)
	await talk("kira",Vector3.BACK*1.58)
	for n in [1,3]:
		city.chapter.visit(n)
		await ticks(12)
		var venue=city.chapter.nearby_venue()
		await arrive_room("aurelia/"+str(n),venue.to_global(Vector3(-2.98,0,venue.front+2.64) if n==1 else Vector3(0,0,venue.back-2.22)))
	check(city.travel(9),"Xinhai")
	await spawn(Vector3(11980.,0,-298.3))
	await ticks(22)
	await talk("mei",Vector3.FORWARD*1.52)
	await rescue()
	await arrive_room("xinhai/tea",Vector3(11980.,0,-303.68))
	check(perform("house","cat"),"adopt")
	await ticks(36)
	check(is_instance_valid(manager.kitchen.kitten),"actual cat")
	if is_instance_valid(manager.kitchen.kitten):
		var at:Vector3=stream.active.to_local(manager.kitchen.kitten.global_position)
		check(absf(at.y-1.005)<.02 and at.z<-.17,"adopted cat on actual sill")
	await arrive_room("xinhai/0",Vector3(11928.4,0,-42.23))
	check(city.travel(10),"Noctis")
	await spawn(Vector3(16013.,0,78.))
	await ticks(22)
	await talk("vera",Vector3.LEFT*1.59)
	for n in [0,2]:
		city.night_city.visit(n)
		await ticks(12)
		await arrive_room("noctis/"+str(n),Vector3(16003.9+100*n,0,82.67))
	check(rooms==Household.ROOMS and regions.size()==4,"coverage")
	check(calls.size()==8,"one cue pair per call")
	print("W5_TOWNS checks=",checks," regions=",regions," rooms=",rooms," child_mounted=",outfits," failures=",issues)
	quit(int(not issues.is_empty()))
