extends RefCounted
## Slots stay in the station's single existing MultiMesh. Each landing has
## a 1.5 x 1.4 m clear well, with the passenger lane on its opposite side.
const Passage = preload("res://native/transport/passage.gd")
var batch: MultiMesh
var slots: Array[int] = []
var decks: Array[Transform3D] = []

func fit(items: Array, centre: Vector3, side: int, edge: Color, infill: Color):
	var deck := centre+Vector3(3.25*side,7.80,.495)
	var width := 3.10
	for s: float in [-1.,1.]:
		var run := 5.3-.495*s
		items.append([deck+Vector3(0,0,s*(.70+run*.5)),Vector3(width,.38,run),edge,3])
		items.append([deck+Vector3(s*1.15,0,0),Vector3(.80,.38,1.40),edge,3])
		items.append([deck+Vector3(.89*side,-3.9,s*.79),Vector3(.092,7.78,.092),infill,3])
	slots.append(items.size())
	var size := Vector3(1.46,.24,1.36)
	decks.append(Transform3D(Basis.from_scale(size),deck-Vector3.UP*7.96))
	items.append([decks[-1].origin,size,edge,3])

func raise_pad(side: float, time: float):
	var index := int(side>0.)
	var xform := decks[index]
	var y := lerpf(-.16,7.88,Passage.lift(time))
	if absf(xform.origin.y-y)<.00001: return
	xform.origin.y = y
	decks[index] = xform
	batch.set_instance_transform(slots[index],xform)
