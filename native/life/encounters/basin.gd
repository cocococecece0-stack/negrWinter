extends "res://native/life/encounters/stage.gd"
var marks := []
## Model-yacht basins on the paved walk, not part of the canal simulation.
func pond():
	var m := Kit.new()
	m.box(Vector3(0,.265,.8),Vector3(7.,.53,2.6),INK,Kit.TILE)
	m.box(Vector3(0,.54,.8),Vector3(6.86,.03,2.44),Color("308389"),Kit.GLASS)
	for i in 2:
		m.box(Vector3(0,.56,-.49+i*2.58),Vector3(7.18,.16,.14),PAPER,Kit.STONE)
		m.box(Vector3(-3.5+i*7.,.56,.8),Vector3(.16,.16,2.58),PAPER,Kit.STONE)
	for x in 15:
		m.box(Vector3(-1.4+.2*x,.64,-.79),Vector3(.19,.09,.83),OAK,Kit.ASH)
	for x in [-1.32,1.32]:
		m.taper(Vector3(x,0,-1.06),.88,.083,.08,GOLD,Kit.METAL)
	mesh(m,"ModelYachtBasin")
	block(Vector3(0,.34,.8),Vector3(7.18,.68,2.76))
	block(Vector3(0,.341,-.875),Vector3(3,.682,.68))
	for i in 3:
		m = Kit.new()
		for j in 7:
			m.box(Vector3(j*.89-2.7,0,0),Vector3(.22+.17*cos(j),.004,.022),BLUE,Kit.GLASS)
		marks.append(mesh(m,"Ripples"))

func ripple():
	for i in 3:
		marks[i].position = Vector3(.21*cos(now+i),.562,.7+.81*sin(now*.87+i*2.))
