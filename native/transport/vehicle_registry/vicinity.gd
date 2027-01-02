extends RefCounted
## One locality per active driver or pilot. Only City._ready's fixed AABBs
## are spatially filtered. Kept entries still read live visibility and relief.
## Zone, retreat and temporary obstacle rows after the city prefix are appended
## on every query, including a same-length remove/append during a rewind.
const REACH := 36.
var owner_id := 0
var centre := Vector3.INF
var cut := 0
var boundary: Array = []
var nearby: Array = []
var fixed_hits := 0
var scans := 0

func _bind(city:Node3D, rows:Array):
	owner_id = city.get_instance_id()
	centre = Vector3.INF
	cut = 0
	for row in rows:
		var node:Node = row[1]
		if node.has_meta("causal_zone") or (node!=city and node.get_parent()!=city): break
		cut += 1
	boundary = rows[cut-1] if cut else []

# The result is a borrowed list for immediate iteration, never a world cache.
func query(city, at:Vector3, radius:float)->Array:
	var rows:Array = city.solids
	if rows.is_empty() or not city is Node3D or radius>=REACH: return rows
	if owner_id!=city.get_instance_id():
		if not city.is_node_ready() or not city.get_script() or city.get_script().resource_path!="res://native/city.gd":
			return rows
		_bind(city,rows)
	if cut==0 or rows.size()<cut or not is_same(rows[cut-1],boundary): return rows
	if maxf(absf(centre.x-at.x),absf(centre.z-at.z))+radius>=REACH:
		centre=at
		scans+=1
		nearby.clear()
		for i in cut:
			var row:Array=rows[i]
			var b:AABB=row[0]
			if b.position.x>at.x+REACH or b.end.x<at.x-REACH: continue
			if b.position.z>at.z+REACH or b.end.z<at.z-REACH: continue
			nearby.append(row)
		fixed_hits=nearby.size()
	if nearby.size()!=fixed_hits: nearby.resize(fixed_hits)
	for i in range(cut,rows.size()): nearby.append(rows[i])
	return nearby
