extends "res://tools/life/expedition.gd"
## Hold a real pedestrian crossing on north sidewalk; no direct NPC commands.
func _run():
	if not "--disposable" in OS.get_cmdline_user_args() or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	seed(7301)
	var hz:=30 if "--30" in OS.get_cmdline_user_args() else 60
	Engine.physics_ticks_per_second=hz
	await launch()
	check(city.travel(0),"north")
	await ticks(12)
	var crowd=p.life.citizens.crowd
	var person=crowd.get_child(1)
	var start:Vector3=person.global_position
	var line:=start.z+4.
	var stagger:=.45 if "--offset" in OS.get_cmdline_user_args() else 0.
	await spawn(Vector3(start.x+stagger,0.,line))
	var gap:=INF
	var max_z:float=start.z
	var max_offset:=0.
	for k in hz*12:
		var pos:Vector3=person.global_position
		gap=minf(gap,Vector2(pos.x-p.position.x,pos.z-p.position.z).length())
		max_offset=maxf(max_offset,absf(pos.x-start.x))
		max_z=maxf(max_z,pos.z)
		await physics_frame
	print("W11_SIDEWALK ",JSON.stringify({"hz":hz,"from":str(start),"player":str(p.position),"end":str(person.global_position),"past_m":max_z-line,"minimum_m":gap,"deviation_m":max_offset}))
	check(max_z-line>2.,"resume past a stationary player")
	check(gap>.76,"clearance")
	check(absf(person.global_position.x-start.x)<.08,"return to lane")
	var old_z:float=person.global_position.z
	await spawn(Vector3(start.x,0.,80.))
	await ticks(hz*5)
	var remote:float=absf(person.global_position.z-old_z)
	print("W11_OFFSCREEN ",remote," visible=",person.is_visible_in_tree()," pool=",crowd.get_child_count())
	check(remote>1. and not person.is_visible_in_tree(),"offscreen schedule")
	check(crowd.get_child_count()==2,"fixed pool")
	if issues.is_empty(): print("W11_SIDEWALK_PASS ",hz)
	quit(int(not issues.is_empty()))
