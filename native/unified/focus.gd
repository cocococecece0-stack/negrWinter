extends RefCounted
## Aim assistance for the original clock arena only. Targets are existing
## story actors. Selecting never advances a quest or deals damage.
const O=preload("../interface/options.gd")
const Glass=preload("../mobile/skin.gd")
const CONE:=.927184 # cos(22 degrees)
var locked:Node3D
var candidate:Node3D
var next_scan:=0.
var suppressed:=false

func clear():
	locked=null
	candidate=null
	next_scan=0.
	suppressed=false

func clear_path(game,a:Vector3,b:Vector3)->bool:
	var bounds:=AABB(a,Vector3.ZERO).expand(b).grow(.01)
	for entry in game.city.solids:
		var solid:AABB=entry[0]
		if not bounds.intersects(solid) or not entry[1].visible: continue
		if solid.intersects_segment(a,b)!=null: return false
	return true

func eligible(game,node:Node3D,wide:bool)->bool:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.visible: return false
	if node==game.boss:
		if game.stage!=3 or game.boss_hp<=0: return false
	elif not node in game.drones: return false
	var origin:Vector3=game.hero.position+Vector3.UP*1.25
	var offset:=node.position-origin
	if offset.length_squared()>pow(91. if node==game.boss else 77.,2.): return false
	if not wide and offset.normalized().dot(-Basis.from_euler(Vector3(game.pitch,game.yaw,0)).z)<CONE: return false
	return clear_path(game,origin,node.position) and clear_path(game,game.cam.position,node.position)

func options(game)->Array:
	var list:=[]
	for actor in [game.boss]+game.drones:
		if eligible(game,actor,false): list.append(actor)
	list.sort_custom(func(a,b): return game.hero.position.distance_squared_to(a.position)<game.hero.position.distance_squared_to(b.position))
	return list

func cycle(game):
	if game.car.occupied or game.ui.menu!="": return
	var pool:=options(game)
	if pool.is_empty(): clear(); return
	var index:=pool.find(locked) if is_instance_valid(locked) else -1
	locked=pool[(index+1)%pool.size()]
	candidate=locked
	suppressed=false

func target(game):
	if is_instance_valid(locked) and eligible(game,locked,true): return locked
	if O.values.assist==0 or suppressed: return null
	if is_instance_valid(candidate) and eligible(game,candidate,false): return candidate
	var pool:=options(game)
	return null if pool.is_empty() else pool.front()

func tick(game,delta:float,held:bool):
	if game.car.occupied or game.car.swinging or game.wallwalk.active:
		clear()
		return
	if not held: suppressed=false
	next_scan-=delta
	if next_scan<=0.:
		next_scan=.10
		if is_instance_valid(locked) and not eligible(game,locked,true):
			clear()
			suppressed=held
		if is_instance_valid(locked): candidate=locked
		elif not is_instance_valid(candidate) or not eligible(game,candidate,false):
			var pool:=options(game)
			candidate=null if pool.is_empty() else pool.front()
	if not is_instance_valid(candidate) or suppressed: return
	var fixed:=is_instance_valid(locked)
	if not fixed and (not held or O.values.assist==0): return
	var vec:Vector3=candidate.position-(game.hero.position+Vector3.UP*1.25)
	var a:=1.-exp(-delta*(12. if fixed else (7. if O.values.assist==2 else 2.6)))
	game.yaw=lerp_angle(game.yaw,atan2(-vec.x,-vec.z),a)
	game.pitch=lerpf(game.pitch,clampf(atan2(vec.y,Vector2(vec.x,vec.z).length()),-1.27,1.39),a)

func draw(c:CanvasItem,game):
	if not is_instance_valid(locked) or game.cam.is_position_behind(locked.position): return
	var pt:Vector2=game.cam.unproject_position(locked.position)
	var safe:=Glass.bounds(c.get_viewport_rect().size)
	if not safe.grow(-48.).has_point(pt): return
	var distance:float=game.hero.position.distance_to(locked.position)
	var boss:bool=locked==game.boss
	var radius:=clampf((3000. if boss else 730.)/maxf(1.,distance),26.,92.)
	if not safe.encloses(Rect2(pt-Vector2.ONE*radius,Vector2.ONE*radius*2.)): return
	for sx in [-1.,1.]:
		for sy in [-1.,1.]:
			var corner:=pt+Vector2(sx,sy)*radius
			c.draw_polyline(PackedVector2Array([corner-Vector2(sx*14.,0),corner,corner-Vector2(0,sy*14.)]),Glass.GOLD,2.4,true)
	var hp:int=game.boss_hp if boss else ceili(locked.get_meta("hp"))
	var plate:=Rect2(pt-Vector2(103,radius+45),Vector2(206,34))
	if not safe.encloses(plate): return
	Glass.panel(c,plate,false,14)
	Glass.text(c,plate.position+Vector2(4,17),"%s  ·  %d HP  ·  %d м"%["Страж" if boss else "Дрон",hp,roundi(distance)],198,16,Glass.PEARL,true)
