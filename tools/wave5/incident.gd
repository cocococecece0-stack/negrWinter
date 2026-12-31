extends "res://tools/wave4/play.gd"
## Reuse the production entrance, measured stops and ledger. The clock is
## explicitly advanced at service boundaries. No fake orders or worker scenes.
var sightings:=0
var max_active:=0
var tested:=0

func check_site(id:String,service:String):
	var row:Dictionary=core.network.zones[id]
	var p:Vector3=row.point
	if row.chart==-1:
		city.country.resume({"version":1,"x":p.x,"z":p.z,"frame":0,"gt":false,"yaw":0.})
		await step(7)
		p-=G.SHIFT[city.country.frame]
	elif row.chart>=0: city.stream(p)
	actor.position=p+Vector3.UP*(.03 if core.atlas else 1.04)+row.along.cross(Vector3.UP)*2.55
	if not core.atlas: actor.velocity=Vector3.ZERO
	await step(15)
	core.refresh()
	assert(core.live.has(id),id)
	var unit=core.live[id]
	var pool=core.get_node("ImpactSleeve")
	var bursts:int=pool.bursts
	var baseline:Mesh=unit.visual.mesh
	var scores:Dictionary=core.db.projections.get("item",{}).duplicate(true)
	core.checkpoint()
	var impact:Dictionary=core.strike(id,service)
	assert(impact.ok,str(impact))
	await step(3)
	var event:String=core.last_hit(id)
	assert(unit.stage==1 and unit.visual.mesh!=baseline and unit.panels[0].disabled)
	assert(pool.bursts==bursts+1 and pool.key==event and pool.target==id)
	assert(pool.multimesh.visible_instance_count in [-1,6] and pool.multimesh.instance_count==6)
	assert(not core.active_route().is_empty())
	var count:int=core.db.seq
	assert(core.inspect(id))
	assert(core.db.seq==count and pool.bursts==bursts+1)
	core.clear_preview()
	assert(core.restore_id(event).ok)
	await step(4)
	assert(unit.stage==0 and not unit.panels[0].disabled and not pool.visible)
	assert(core.restore_id(event).duplicate)
	for i in 3:
		assert(core.strike(id,service).ok)
		await step(2)
		assert(unit.stage==i+1 and unit.panels[i].disabled)
	assert(not core.strike(id,service).ok)
	assert(pool.bursts==bursts+4)
	var team=core.responders[id]
	var eta:=float(core.get_projection("dispatch",id).seconds)-24.
	core.db.advance(eta)
	await step(4)
	core.refresh()
	assert(unit.repair and team.phase=="response",str([id,team.phase]))
	var n:int=team.workers.size()
	assert(n>=1 and n<=2 and core.responders.size()<=2)
	var start:Vector3=team.position
	sightings+=n
	max_active=maxi(max_active,n)
	core.db.advance(8.)
	await step(5)
	assert(team.phase=="repair" and unit.repair)
	for worker in team.workers:
		assert(worker.rig.get_bone_count()>0 and worker.get_meta("order_id")==team.order_id)
	core.db.advance(9.5)
	await step(3)
	assert(team.depart and team.workers.is_empty())
	assert(team.position.distance_to(start)>.1)
	core.db.advance(8.)
	await step(4)
	assert(unit.stage==0 and not unit.repair and core.responders.is_empty())
	for panel in unit.panels: assert(not panel.disabled)
	assert(core.active_route().is_empty() and unit.visual.mesh==baseline)
	assert(core.strike(id,service).ok)
	await step(2)
	core.world.restore_checkpoint()
	await step(4)
	assert(unit.stage==0 and not unit.panels[0].disabled and core.responders.is_empty())
	assert(core.db.projections.get("item",{})==scores)
	tested+=1
	print("SITE ",id," team=",team_name(row,service)," workers=",n," closure/repair/local/macro=ok")

func team_name(row,requested):
	return "masons" if row.region=="NOCTIS" else requested

func run():
	assert("--disposable" in OS.get_cmdline_user_args() and not OS.get_environment("XDG_DATA_HOME").is_empty())
	assert(change_scene_to_file("res://native/main.tscn")==OK)
	await step(7)
	game=current_scene
	core=game.causal
	actor=game.hero
	game.ui.toggle("")
	await check_site("atlas.gate.0","repair")
	game.command(KEY_M)
	game.command(KEY_8)
	await step(10)
	game=current_scene
	core=game.causal
	actor=game.player
	city=game.districts
	game.mission._set_stage(3)
	game.mission._process(.016)
	game.get_node("MissionHUD").explore()
	city.signals=255
	game.world.progress.merge({"aurelia_stage":3,"aurelia_ending":"send","xinhai_canal":3,"xinhai_grid":7,"noctis_seals":4,"noctis_streets":7},true)
	for pair in [[0,"morozov.stop.0","rescue"],[8,"aurelia.plaza.0","medical"],[9,"xinhai.pier.0","patrol"],[10,"noctis.court.0","repair"],[0,core.network.regions.CORRIDORS[0],"repair"]]:
		assert(city.travel(pair[0]))
		await step(6)
		await check_site(pair[1],pair[2])
	assert(sightings>=6 and tested==6)
	game.queue_free()
	await step(12)
	print("INCIDENT_PASS charts=",tested," workers=",sightings," max_per_site=",max_active)
	quit()
