extends "res://tools/life/expedition.gd"
const SetPiece = preload("res://native/life/encounters/place.gd")
## Copy this single probe into the reference checkout. No branch-only constants.
const STOPS := [
	[0,-1,"02",Vector3(12.93,0,-1.76)],
	[1,-1,"01",Vector3(-1978.36,0,11.3)],
	[6,-1,"04",Vector3(2019,0,4012.7)],
	[4,-1,"06",Vector3(-1979,0,4013.8)],
	[8,2,"09",Vector3(7973.87,0,430.38)],
	[8,3,"10",Vector3(8422,0,410.79)],
	[8,0,"13",Vector3(8021.03,0,12.48)],
	[8,3,"14",Vector3(8376.73,0,410.63)],
	[9,-1,"17",Vector3(12003.37,0,7.42)],
	[9,-1,"20",Vector3(12107,0,11.75)],
	[9,-1,"22",Vector3(12008,0,-290)],
	[9,-1,"24",Vector3(12198.25,0,16.27)],
	[10,1,"25",Vector3(16084.98,0,86.76)],
	[10,0,"26",Vector3(15985.71,0,78.53)],
	[10,1,"28",Vector3(16156,32,24.82)],
	[10,2,"30",Vector3(16200,0,68.5)],
	[0,-1,"out",Vector3(4,0,28)]
]

func _run():
	if OS.get_environment("XDG_DATA_HOME").is_empty() or not OS.get_cmdline_user_args().has("--life-test"):
		quit(2)
		return
	await launch()
	if not demo.transit.opened: demo.transit.toggle()
	demo.transit.choose(0)
	await ticks(5)
	for row in STOPS:
		if city.district!=row[0]: check(city.travel(row[0]),"travel")
		if row[0]==8: city.chapter.visit(row[1])
		if row[0]==10: city.night_city.visit(row[1])
		await spawn(row[3])
		await ticks(45)
		var samples := []
		for i in 9:
			await ticks(3)
			samples.append(OS.get_static_memory_usage())
		samples.sort()
		var leased := 0
		for child in p.life.get_children():
			if child is SetPiece: leased+=1
		var r = p.life.encounters.active
		check(leased<=1 and (r!=null)==bool(leased),"single lease")
		check(row[2]!="out" or not r,"released")
		print("SAMPLE ",row[2]," ",r.id if r else "none"," ",samples[4]," ",get_node_count()," ",leased," ",r.find_children("*","",true,false).size()+1 if r else 0," ",p.position)
	print("PROFILE ",checks," checks ",issues.size()," issues")
	quit(int(not issues.is_empty()))
