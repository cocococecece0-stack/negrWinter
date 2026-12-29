extends RefCounted
## Optional payload from campaign or transport. Only value types cross this
## boundary. The sender owns all unlocks, choices and saves.
signal changed
var journal:=[]
var places:=[]
var closures:=[]
var version:=0

func publish(entries:Array,points:Array,closed:Array) -> bool:
	var ids:={}
	for event in entries:
		if not (event is Dictionary and event.get("id") is String and event.get("title") is String): return false
		if ids.has(event.id) or event.id.is_empty(): return false
		ids[event.id]=true
	for item in points:
		if not item is Array or item.size()!=5 or not item[0] is String or not item[1] is Vector2 or not item[1].is_finite(): return false
		if not item[2] is String or not item[3] is int or item[4] not in [0,1,2,3]: return false
	for box in closed:
		if not box is Rect2 or not box.has_area() or not box.is_finite(): return false
	journal=entries.duplicate(true)
	places=points.duplicate(true)
	closures=closed.duplicate()
	version+=1
	changed.emit()
	return true
