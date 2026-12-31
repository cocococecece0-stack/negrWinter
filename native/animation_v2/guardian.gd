extends RefCounted
const Art=preload("res://assets/characters/creatures_v4/articulation.gd")
var sentinel:Node3D
var progress:=0.
var phase:="sleep"
func bind(game,tier:String):
	sentinel=Art.spawn("sentinel",tier)
	game.boss.add_child(sentinel)
	sentinel.scale=Vector3.ONE*2.45
	sentinel.position.y=-3.1
	for i in game.city.gates.size():
		var base:Vector3=game.city.gates[i]
		var gate=Art.gate_at(Transform3D(Basis.IDENTITY,base),Art.GATES[i%4],tier)
		gate.name="Gate"+str(i)
		gate.set_meta("anchor","atlas.gate."+str(i))
		game.city.add_child(gate)
		for part in gate.find_children("*","MeshInstance3D",true,false):
			part.visibility_range_end=135.
			part.visibility_range_end_margin=8.

func update(game,dt:float):
	if not game.boss.visible:return
	progress=move_toward(progress,clampf(1.25-game.enemy_time,.0,1.),dt*2.6)
	phase="awake" if progress>.55 else "rest"
	game.boss.rotation.y=sin(game.seconds*.43)*.24
	Art.pose(sentinel,"sentinel","rest","awake",progress)
